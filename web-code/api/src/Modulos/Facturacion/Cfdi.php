<?php
declare(strict_types=1);
namespace Dojo\Modulos\Facturacion;

use Dojo\Modulos\Bitacora\Bitacora;
use Dojo\Modulos\Catalogos\Tarifas;
use Dojo\Modulos\Pagos\Pasarela\Llaves;
use Dojo\Nucleo\{Db, ErrorApi, Peticion};

/**
 * Facturación electrónica (CFDI 4.0 de ingreso, PUE) de un pago ya cobrado.
 *
 * - Una factura por pago (se puede volver a facturar si la anterior se canceló).
 * - Conceptos = las líneas del recibo (mensualidad de cada alumno, inscripción, examen, recargo, producto), al precio
 *   que se cobró. Con IVA "incluido" el total no cambia: se desglosa base + 16 %.
 * - Modo prueba: se arma todo aquí (UUID y XML de mentira, "sin validez fiscal"), no se habla con ningún PAC.
 *   Modo sandbox: Facturama de pruebas (timbra de verdad pero sin validez). Modo real: Facturama producción.
 */
final class Cfdi
{
    /** c_RegimenFiscal (los que puede tener un cliente o el dojo). f = persona física, m = moral */
    public const REGIMENES = [
        '601' => ['General de Ley Personas Morales', 'm'], '603' => ['Personas Morales con Fines no Lucrativos', 'm'],
        '605' => ['Sueldos y Salarios e Ingresos Asimilados a Salarios', 'f'], '606' => ['Arrendamiento', 'f'],
        '607' => ['Régimen de Enajenación o Adquisición de Bienes', 'f'], '608' => ['Demás ingresos', 'f'],
        '611' => ['Ingresos por Dividendos (socios y accionistas)', 'f'], '612' => ['Personas Físicas con Actividades Empresariales y Profesionales', 'f'],
        '614' => ['Ingresos por intereses', 'f'], '615' => ['Régimen de los ingresos por obtención de premios', 'f'],
        '616' => ['Sin obligaciones fiscales', 'f'], '620' => ['Sociedades Cooperativas de Producción', 'm'],
        '621' => ['Incorporación Fiscal', 'f'], '622' => ['Actividades Agrícolas, Ganaderas, Silvícolas y Pesqueras', 'm'],
        '623' => ['Opcional para Grupos de Sociedades', 'm'], '624' => ['Coordinados', 'm'],
        '625' => ['Actividades Empresariales con ingresos a través de Plataformas Tecnológicas', 'f'],
        '626' => ['Régimen Simplificado de Confianza', 'fm'],
    ];
    /** Usos de CFDI que tienen sentido para una mensualidad, y con qué regímenes se permiten */
    public const USOS = [
        'G03' => ['Gastos en general', ['601', '603', '606', '612', '620', '621', '622', '623', '624', '625', '626']],
        'G01' => ['Adquisición de mercancías', ['601', '603', '606', '612', '620', '621', '622', '623', '624', '625', '626']],
        'S01' => ['Sin efectos fiscales', null],
    ];
    public const MOTIVOS = ['02' => 'Tiene errores (sin relación)', '03' => 'La operación no se llevó a cabo'];
    /** Receptor de la factura global (regla 2.7.1.21 de la RMF) */
    public const PUBLICO = ['rfc' => 'XAXX010101000', 'nombre' => 'PUBLICO EN GENERAL', 'regimen' => '616', 'uso' => 'S01'];
    private const MESES = ['', 'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

    public static function config(): array
    {
        try { return Db::uno('SELECT * FROM facturacion_config WHERE id = 1') ?? ['modo' => 'apagado']; }
        catch (\Throwable) { return ['modo' => 'apagado']; }   // sin el parche 019
    }

    public static function modo(): string
    {
        return (string) (self::config()['modo'] ?? 'apagado');
    }

    public static function cliente(array $cfg): Facturama
    {
        $pass = Llaves::descifrar($cfg['password_cifrado'] ?? null);
        if (!$cfg['usuario'] || !$pass) throw new ErrorApi('Falta el usuario o la contraseña de Facturama (Configuración → Facturación)', 409);
        return new Facturama((string) $cfg['usuario'], $pass, $cfg['modo'] !== 'real');
    }

    /** RFC que factura por esa sucursal: el suyo o, si no tiene, el general */
    public static function emisorPara(int $sucursalId): ?array
    {
        return Db::uno('SELECT * FROM emisores_fiscales WHERE activo = 1 AND (sucursal_id = ? OR sucursal_id IS NULL) ORDER BY sucursal_id IS NULL, id LIMIT 1', [$sucursalId]);
    }

    public static function rfcValido(string $rfc): bool
    {
        return (bool) preg_match('/^[A-ZÑ&]{3,4}\d{6}[A-Z0-9]{3}$/u', $rfc);
    }

    /**
     * Revisa y limpia los datos fiscales del cliente. @return array{rfc, razon_social, regimen_fiscal, cp_fiscal, uso_cfdi, email}
     */
    public static function receptor(array $d): array
    {
        $rfc = mb_strtoupper(preg_replace('/[\s-]/', '', (string) ($d['rfc'] ?? '')));
        $nombre = trim(preg_replace('/\s+/', ' ', mb_strtoupper((string) ($d['razon_social'] ?? ''))));
        $reg = (string) ($d['regimen_fiscal'] ?? '');
        $cp = trim((string) ($d['cp_fiscal'] ?? ''));
        $uso = (string) ($d['uso_cfdi'] ?? 'G03');
        $email = trim((string) ($d['email'] ?? ''));
        if (!self::rfcValido($rfc)) throw new ErrorApi('El RFC no es válido (12 caracteres empresa, 13 persona)', 422, ['campo' => 'rfc']);
        if ($rfc === 'XAXX010101000' || $rfc === 'XEXX010101000') throw new ErrorApi('Para público en general no se hace factura a nombre de nadie', 422, ['campo' => 'rfc']);
        if (mb_strlen($nombre) < 3) throw new ErrorApi('Escribe el nombre o razón social tal como viene en la constancia de situación fiscal', 422, ['campo' => 'razon_social']);
        if (preg_match('/\b(S\.?\s?A\.?|S\.?\s?DE\s?R\.?\s?L\.?)\s+DE\s+C\.?\s?V\.?\s*$/u', $nombre)) {
            throw new ErrorApi('Sin "S.A. de C.V." ni el tipo de sociedad: el nombre va como en la constancia, sin el régimen societario', 422, ['campo' => 'razon_social']);
        }
        if (!isset(self::REGIMENES[$reg])) throw new ErrorApi('Elige el régimen fiscal', 422, ['campo' => 'regimen_fiscal']);
        $persona = strlen($rfc) === 13 ? 'f' : 'm';
        if (!str_contains(self::REGIMENES[$reg][1], $persona)) throw new ErrorApi($persona === 'f' ? 'Ese régimen es de empresas y el RFC es de persona' : 'Ese régimen es de personas y el RFC es de empresa', 422, ['campo' => 'regimen_fiscal']);
        if (!preg_match('/^\d{5}$/', $cp)) throw new ErrorApi('El código postal fiscal tiene 5 números (el de la constancia)', 422, ['campo' => 'cp_fiscal']);
        if (!isset(self::USOS[$uso])) throw new ErrorApi('Elige el uso de la factura', 422, ['campo' => 'uso_cfdi']);
        if (self::USOS[$uso][1] !== null && !in_array($reg, self::USOS[$uso][1], true)) throw new ErrorApi('Con ese régimen el uso debe ser "S01 Sin efectos fiscales"', 422, ['campo' => 'uso_cfdi']);
        if ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) throw new ErrorApi('El correo no es válido', 422, ['campo' => 'email']);
        return ['rfc' => $rfc, 'razon_social' => mb_substr($nombre, 0, 150), 'regimen_fiscal' => $reg, 'cp_fiscal' => $cp, 'uso_cfdi' => $uso, 'email' => $email ?: null];
    }

    /** Guarda (o actualiza) los datos fiscales del responsable. @return int id del perfil */
    public static function guardarPerfil(int $responsableId, array $r): int
    {
        $p = Db::uno('SELECT id FROM perfiles_fiscales WHERE responsable_id = ? ORDER BY id DESC LIMIT 1', [$responsableId]);
        if ($p) {
            Db::ejecutar('UPDATE perfiles_fiscales SET rfc = ?, razon_social = ?, regimen_fiscal = ?, cp_fiscal = ?, uso_cfdi = ?, email = ?, actualizado = NOW() WHERE id = ?',
                [$r['rfc'], $r['razon_social'], $r['regimen_fiscal'], $r['cp_fiscal'], $r['uso_cfdi'], $r['email'], $p['id']]);
            return (int) $p['id'];
        }
        return Db::insertar('INSERT INTO perfiles_fiscales (responsable_id, rfc, razon_social, regimen_fiscal, cp_fiscal, uso_cfdi, email, actualizado) VALUES (?, ?, ?, ?, ?, ?, ?, NOW())',
            [$responsableId, $r['rfc'], $r['razon_social'], $r['regimen_fiscal'], $r['cp_fiscal'], $r['uso_cfdi'], $r['email']]);
    }

    public static function perfil(int $responsableId): ?array
    {
        try {
            return Db::uno('SELECT rfc, razon_social, regimen_fiscal, cp_fiscal, uso_cfdi, email FROM perfiles_fiscales WHERE responsable_id = ? ORDER BY id DESC LIMIT 1', [$responsableId]);
        } catch (\Throwable) { return null; }
    }

    /** Factura vigente (timbrada o en cancelación) de un pago */
    public static function dePago(int $pagoId): ?array
    {
        try {
            return Db::uno('SELECT * FROM facturas WHERE pago_id = ? AND estado IN ("timbrada","cancelando","pendiente") ORDER BY id DESC LIMIT 1', [$pagoId]);
        } catch (\Throwable) { return null; }
    }

    /** Factura global vigente que ya incluye este pago */
    public static function enGlobal(int $pagoId): ?array
    {
        try {
            return Db::uno('SELECT f.* FROM factura_global_pagos g JOIN facturas f ON f.id = g.factura_id
                            WHERE g.pago_id = ? AND f.estado IN ("timbrada","cancelando","pendiente") ORDER BY f.id DESC LIMIT 1', [$pagoId]);
        } catch (\Throwable) { return null; }   // sin el parche 020
    }

    public static function nombreMes(string $periodo): string
    {
        return self::MESES[(int) substr($periodo, 5, 2)] . ' ' . substr($periodo, 0, 4);
    }

    /**
     * ¿Se puede facturar este pago? null = sí; si no, el motivo en palabras.
     */
    public static function motivoNoFacturable(array $pago, array $cfg): ?string
    {
        if (($cfg['modo'] ?? 'apagado') === 'apagado') return 'La facturación no está activa';
        if ($pago['estado'] !== 'aprobado') return 'Solo se facturan pagos aprobados';
        if ($pago['metodo'] === 'saldo_favor') return 'Se pagó con saldo a favor: ese dinero ya se facturó cuando entró';
        if (self::dePago((int) $pago['id'])) return 'Este pago ya tiene factura';
        if ($g = self::enGlobal((int) $pago['id'])) return 'Este pago ya va en la factura global de ' . self::nombreMes((string) $g['periodo']) . ': ya no se puede facturar aparte';
        $limite = (new \DateTimeImmutable('today'))->modify('-' . (int) ($cfg['plazo_dias'] ?? 30) . ' days')->format('Y-m-d');
        if (substr((string) $pago['fecha'], 0, 10) < $limite) return 'Ya pasó el plazo para facturar este pago (' . (int) $cfg['plazo_dias'] . ' días)';
        return null;
    }

    /**
     * Conceptos de la factura a partir de las líneas del recibo. @return list<array{clave, unidad, descripcion, total, base, iva}> en centavos
     */
    public static function conceptos(int $pagoId, array $cfg): array
    {
        $lineas = Db::todos('SELECT d.monto_cobrado, d.descuento_aplicado, d.periodo, c.nombre concepto, c.tipo, c.clave_sat, c.unidad_sat,
                                    CONCAT(pe.nombre, " ", pe.apellido_paterno) alumno
                             FROM pago_detalles d JOIN conceptos c ON c.id = d.concepto_id
                             LEFT JOIN alumnos a ON a.id = d.alumno_id LEFT JOIN personas pe ON pe.id = a.persona_id
                             WHERE d.pago_id = ? ORDER BY d.id', [$pagoId]);
        $out = [];
        foreach ($lineas as $l) {
            $total = Tarifas::aCentavos((string) $l['monto_cobrado']) - Tarifas::aCentavos((string) $l['descuento_aplicado']);
            if ($total <= 0) continue;   // línea con 100 % de descuento: no se factura
            $desc = $l['concepto'];
            if ($l['periodo'] && preg_match('/^(\d{4})-(\d{2})$/', $l['periodo'], $m)) $desc .= ' ' . self::MESES[(int) $m[2]] . ' ' . $m[1];
            if ($l['alumno']) $desc .= ' · ' . $l['alumno'];
            [$base, $iva] = ($cfg['iva'] ?? 'incluido') === 'incluido' ? self::desglosar($total) : [$total, 0];
            $out[] = ['clave' => $l['clave_sat'] ?: $cfg['clave_sat'], 'unidad' => $l['unidad_sat'] ?: ($l['tipo'] === 'producto' ? 'H87' : 'E48'),
                      'descripcion' => mb_substr($desc, 0, 1000), 'total' => $total, 'base' => $base, 'iva' => $iva];
        }
        return $out;
    }

    /** Total con IVA incluido → [base, iva] en centavos, con base + round(base × 16 %) = total exacto */
    public static function desglosar(int $total): array
    {
        $b0 = (int) round($total / 1.16);
        foreach ([$b0, $b0 - 1, $b0 + 1, $b0 - 2, $b0 + 2] as $b) {
            if ($b + (int) round($b * 0.16) === $total) return [$b, $total - $b];
        }
        return [$b0, $total - $b0];
    }

    /** Forma de pago del SAT según cómo se cobró */
    public static function formaPago(array $pago): string
    {
        return match ($pago['metodo']) {
            'efectivo' => '01',
            'transferencia' => '03',
            'saldo_favor' => '17',
            default => (function () use ($pago) {   // Mercado Pago: depende del medio
                $medio = (string) (Db::uno('SELECT medio FROM pagos_en_linea WHERE pago_id = ?', [$pago['id']])['medio'] ?? '');
                if (str_starts_with($medio, 'deb')) return '28';
                if (in_array($medio, ['visa', 'master', 'amex', 'naranja', 'carnet', 'mercadopagocard'], true)) return '04';
                if ($medio === 'oxxo' || $medio === 'paycash') return '01';
                if ($medio === 'clabe' || $medio === 'spei' || $medio === 'bank_transfer') return '03';
                return '31';   // intermediario de pagos (saldo de Mercado Pago u otro)
            })(),
        };
    }

    /**
     * Timbra la factura de un pago. @return array la fila de facturas
     */
    public static function emitir(Peticion $req, int $pagoId, array $receptor, string $solicitadaEn): array
    {
        $cfg = self::config();
        $pago = Db::uno('SELECT * FROM pagos WHERE id = ?', [$pagoId]);
        if (!$pago) throw new ErrorApi('Pago no encontrado', 404);
        if ($m = self::motivoNoFacturable($pago, $cfg)) throw new ErrorApi($m, 409);
        if ($solicitadaEn === 'app' && empty($cfg['permitir_app'])) throw new ErrorApi('Tu dojo hace las facturas en recepción. Pídela ahí.', 409);
        $emisor = self::emisorPara((int) $pago['sucursal_id']);
        if (!$emisor) throw new ErrorApi('Falta el RFC que factura (Configuración → Facturación)', 409);
        $conceptos = self::conceptos($pagoId, $cfg);
        if (!$conceptos) throw new ErrorApi('Este pago no tiene nada que facturar (todo fue descuento)', 409);
        $r = self::receptor($receptor);
        $perfilId = $pago['responsable_id'] ? self::guardarPerfil((int) $pago['responsable_id'], $r) : null;
        if (!$perfilId) throw new ErrorApi('Este pago no tiene responsable: no se puede facturar desde aquí', 409);

        $sub = array_sum(array_column($conceptos, 'base'));
        $iva = array_sum(array_column($conceptos, 'iva'));
        $total = array_sum(array_column($conceptos, 'total'));
        $forma = self::formaPago($pago);
        $origen = $cfg['modo'] === 'prueba' ? 'prueba' : $cfg['modo'];

        // Se aparta el folio y se registra "pendiente" (así dos clics no timbran dos veces)
        $id = Db::transaccion(function () use ($pago, $emisor, $cfg, $perfilId, $r, $forma, $sub, $iva, $total, $origen, $solicitadaEn, $req) {
            Db::uno('SELECT id FROM pagos WHERE id = ? FOR UPDATE', [$pago['id']]);
            if (self::dePago((int) $pago['id'])) throw new ErrorApi('Este pago ya tiene factura', 409);
            $folio = (int) (Db::uno('SELECT MAX(folio) f FROM facturas WHERE emisor_id = ? AND serie = ? FOR UPDATE', [$emisor['id'], $cfg['serie']])['f'] ?? 0) + 1;
            return Db::insertar('INSERT INTO facturas (pago_id, perfil_fiscal_id, emisor_id, estado, origen, serie, folio, rfc_receptor, nombre_receptor, regimen_receptor, cp_receptor, uso_cfdi,
                                 email_receptor, forma_pago, subtotal, iva, total, solicitada_en, creado_por) VALUES (?, ?, ?, "pendiente", ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                [$pago['id'], $perfilId, $emisor['id'], $origen, $cfg['serie'], $folio, $r['rfc'], $r['razon_social'], $r['regimen_fiscal'], $r['cp_fiscal'], $r['uso_cfdi'],
                 $r['email'], $forma, Tarifas::aPesos($sub), Tarifas::aPesos($iva), Tarifas::aPesos($total), $solicitadaEn, $req->ctx['usuario_id']]);
        });
        $f = Db::uno('SELECT * FROM facturas WHERE id = ?', [$id]);

        try {
            self::timbrar($f, $emisor, $conceptos, $cfg);
        } catch (\Throwable $e) {
            // No se timbró: se borra el intento (el folio interno se puede repetir) y se avisa el motivo
            Db::ejecutar('DELETE FROM facturas WHERE id = ? AND estado = "pendiente"', [$id]);
            throw $e instanceof ErrorApi ? $e : new ErrorApi('No se pudo timbrar: ' . $e->getMessage(), 502);
        }
        $f = Db::uno('SELECT * FROM facturas WHERE id = ?', [$id]);
        Bitacora::alta($req, 'facturas', $id, ['pago_id' => $pago['id'], 'uuid' => $f['uuid_sat'], 'rfc' => $r['rfc'], 'total' => $f['total'], 'origen' => $origen], (int) $pago['sucursal_id']);
        return $f;
    }

    /** Timbra una factura ya registrada como "pendiente" (en prueba, aquí; si no, con Facturama) y guarda UUID y XML */
    private static function timbrar(array $f, array $emisor, array $conceptos, array $cfg): void
    {
        $id = (int) $f['id'];
        if ($f['origen'] === 'prueba') {
            $uuid = self::uuidPrueba();
            $xml = self::xmlPrueba($f, $emisor, $conceptos, $uuid, $cfg);
            Db::ejecutar('UPDATE facturas SET estado = "timbrada", uuid_sat = ?, xml = ?, fecha_timbrado = NOW() WHERE id = ?', [$uuid, $xml, $id]);
            return;
        }
        $pac = self::cliente($cfg);
        $resp = $pac->emitir(self::json($f, $emisor, $conceptos, $cfg));
        $uuid = (string) ($resp['TaxStamp']['Uuid'] ?? $resp['Complement']['TaxStamp']['Uuid'] ?? '');
        $pacId = (string) ($resp['Id'] ?? '');
        if ($uuid === '' || $pacId === '') throw new ErrorApi('Facturama no regresó el folio fiscal (UUID)', 502);
        $xml = isset($resp['XmlBase64']) ? base64_decode((string) $resp['XmlBase64']) : null;
        if (!$xml) { try { $xml = $pac->documento($pacId, 'xml'); } catch (\Throwable) { $xml = null; } }
        Db::ejecutar('UPDATE facturas SET estado = "timbrada", uuid_sat = ?, pac_id = ?, xml = ?, fecha_timbrado = NOW() WHERE id = ?', [strtoupper($uuid), $pacId, $xml, $id]);
        if ($f['email_receptor']) { try { $pac->enviarCorreo($pacId, (string) $f['email_receptor']); } catch (\Throwable $e) { error_log('Factura ' . $id . ' correo: ' . $e->getMessage()); } }
    }

    /* ---------------- Factura global (público en general) ---------------- */

    /** Sucursales que factura un RFC: la suya o, si es el general, todas las que no tienen RFC propio */
    public static function sucursalesDe(array $emisor): array
    {
        if ($emisor['sucursal_id']) return [(int) $emisor['sucursal_id']];
        return array_map('intval', array_column(Db::todos('SELECT s.id FROM sucursales s WHERE NOT EXISTS
            (SELECT 1 FROM emisores_fiscales e WHERE e.activo = 1 AND e.sucursal_id = s.id)'), 'id'));
    }

    /** Global vigente de un RFC y un mes */
    public static function globalDe(int $emisorId, string $periodo): ?array
    {
        return Db::uno('SELECT * FROM facturas WHERE tipo = "global" AND emisor_id = ? AND periodo = ? AND estado IN ("timbrada","cancelando","pendiente") ORDER BY id DESC LIMIT 1', [$emisorId, $periodo]);
    }

    /**
     * Pagos de ese mes que van en la global: aprobados, de sus sucursales, sin factura a nombre de nadie y que no estén en
     * otra global. Cada uno es un "ticket": su total con IVA desglosado. @return list<array{pago_id, recibo, base, iva, total, forma}>
     */
    public static function pagosParaGlobal(array $emisor, string $periodo, array $cfg): array
    {
        $suc = self::sucursalesDe($emisor);
        if (!$suc) return [];
        $in = implode(',', array_fill(0, count($suc), '?'));
        $pagos = Db::todos("SELECT p.* FROM pagos p WHERE p.estado = 'aprobado' AND p.metodo <> 'saldo_favor' AND p.sucursal_id IN ($in)
                              AND p.fecha >= ? AND p.fecha < DATE_ADD(?, INTERVAL 1 MONTH)
                              AND NOT EXISTS (SELECT 1 FROM facturas f WHERE f.pago_id = p.id AND f.estado IN ('timbrada','cancelando','pendiente'))
                              AND NOT EXISTS (SELECT 1 FROM factura_global_pagos g JOIN facturas f ON f.id = g.factura_id
                                              WHERE g.pago_id = p.id AND f.estado IN ('timbrada','cancelando','pendiente'))
                            ORDER BY p.fecha, p.id", [...$suc, "$periodo-01", "$periodo-01"]);
        $out = [];
        foreach ($pagos as $p) {
            $c = self::conceptos((int) $p['id'], $cfg);
            $total = array_sum(array_column($c, 'total'));
            if ($total <= 0) continue;
            [$base, $iva] = ($cfg['iva'] ?? 'incluido') === 'incluido' ? self::desglosar($total) : [$total, 0];
            $out[] = ['pago_id' => (int) $p['id'], 'recibo' => $p['folio'], 'fecha' => $p['fecha'], 'base' => $base, 'iva' => $iva, 'total' => $total, 'forma' => self::formaPago($p)];
        }
        return $out;
    }

    /** ¿Se puede hacer la global de ese mes? null = sí; si no, el motivo */
    public static function motivoNoGlobal(string $periodo, array $cfg): ?string
    {
        if (($cfg['modo'] ?? 'apagado') === 'apagado') return 'La facturación no está activa';
        if (!preg_match('/^(\d{4})-(0[1-9]|1[0-2])$/', $periodo)) return 'Mes no válido (AAAA-MM)';
        $actual = date('Y-m');
        if ($periodo > $actual) return 'Ese mes todavía no llega';
        if ($periodo === $actual && $cfg['modo'] !== 'prueba') return 'La factura global se hace cuando termina el mes';
        return null;
    }

    /** Resumen de la global de un RFC en un mes (para la pantalla) */
    public static function vistaGlobal(array $emisor, string $periodo, array $cfg): array
    {
        $g = self::globalDe((int) $emisor['id'], $periodo);
        $pagos = $g ? [] : self::pagosParaGlobal($emisor, $periodo, $cfg);
        $motivo = $g ? null : (self::motivoNoGlobal($periodo, $cfg) ?? (!$pagos ? 'No hay pagos sin factura en ese mes' : null));
        $p = fn(int $c) => number_format($c / 100, 2, '.', '');
        return ['emisor_id' => (int) $emisor['id'], 'rfc' => $emisor['rfc'], 'razon_social' => $emisor['razon_social'], 'sucursal_id' => $emisor['sucursal_id'] ? (int) $emisor['sucursal_id'] : null,
                'periodo' => $periodo, 'factura' => $g ? self::fila($g) + ['pagos' => (int) Db::uno('SELECT COUNT(*) n FROM factura_global_pagos WHERE factura_id = ?', [$g['id']])['n']] : null,
                'pagos' => count($pagos), 'subtotal' => $p(array_sum(array_column($pagos, 'base'))), 'iva' => $p(array_sum(array_column($pagos, 'iva'))),
                'total' => $p(array_sum(array_column($pagos, 'total'))), 'recibos' => array_map(fn($x) => ['pago_id' => $x['pago_id'], 'recibo' => $x['recibo'], 'total' => $p($x['total'])], $pagos),
                'se_puede' => $motivo === null, 'motivo' => $motivo];
    }

    /**
     * Timbra la factura global del mes de un RFC. @return array la fila de facturas
     */
    public static function emitirGlobal(Peticion $req, int $emisorId, string $periodo): array
    {
        $cfg = self::config();
        if ($m = self::motivoNoGlobal($periodo, $cfg)) throw new ErrorApi($m, $m === 'Mes no válido (AAAA-MM)' ? 422 : 409, ['campo' => 'periodo']);
        $emisor = Db::uno('SELECT * FROM emisores_fiscales WHERE id = ? AND activo = 1', [$emisorId]);
        if (!$emisor) throw new ErrorApi('RFC no encontrado', 404);
        $origen = $cfg['modo'] === 'prueba' ? 'prueba' : $cfg['modo'];
        [$id, $pagos] = Db::transaccion(function () use ($emisor, $periodo, $cfg, $origen, $req) {
            Db::uno('SELECT id FROM emisores_fiscales WHERE id = ? FOR UPDATE', [$emisor['id']]);
            if (self::globalDe((int) $emisor['id'], $periodo)) throw new ErrorApi('La factura global de ' . self::nombreMes($periodo) . ' ya está hecha', 409);
            $pagos = self::pagosParaGlobal($emisor, $periodo, $cfg);
            if (!$pagos) throw new ErrorApi('No hay pagos sin factura en ' . self::nombreMes($periodo), 409);
            // Forma de pago: la del ticket de mayor importe (guía de llenado del SAT)
            $mayor = $pagos[0];
            foreach ($pagos as $x) if ($x['total'] > $mayor['total']) $mayor = $x;
            $folio = (int) (Db::uno('SELECT MAX(folio) f FROM facturas WHERE emisor_id = ? AND serie = ? FOR UPDATE', [$emisor['id'], $cfg['serie']])['f'] ?? 0) + 1;
            $id = Db::insertar('INSERT INTO facturas (tipo, periodo, pago_id, perfil_fiscal_id, emisor_id, estado, origen, serie, folio, rfc_receptor, nombre_receptor, regimen_receptor, cp_receptor, uso_cfdi,
                                forma_pago, subtotal, iva, total, solicitada_en, creado_por) VALUES ("global", ?, NULL, NULL, ?, "pendiente", ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, "caja", ?)',
                [$periodo, $emisor['id'], $origen, $cfg['serie'], $folio, self::PUBLICO['rfc'], self::PUBLICO['nombre'], self::PUBLICO['regimen'], $emisor['cp_expedicion'], self::PUBLICO['uso'],
                 $mayor['forma'], Tarifas::aPesos(array_sum(array_column($pagos, 'base'))), Tarifas::aPesos(array_sum(array_column($pagos, 'iva'))),
                 Tarifas::aPesos(array_sum(array_column($pagos, 'total'))), $req->ctx['usuario_id'] ?? null]);
            foreach ($pagos as $x) {
                Db::insertar('INSERT INTO factura_global_pagos (factura_id, pago_id, subtotal, iva, total, forma_pago) VALUES (?, ?, ?, ?, ?, ?)',
                    [$id, $x['pago_id'], Tarifas::aPesos($x['base']), Tarifas::aPesos($x['iva']), Tarifas::aPesos($x['total']), $x['forma']]);
            }
            return [$id, $pagos];
        });
        // Un concepto por ticket: "Venta", clave 01010101, unidad ACT, con el folio del recibo
        $conceptos = array_map(fn($x) => ['clave' => '01010101', 'unidad' => 'ACT', 'descripcion' => 'Venta', 'no_id' => $x['recibo'],
                                          'total' => $x['total'], 'base' => $x['base'], 'iva' => $x['iva']], $pagos);
        $f = Db::uno('SELECT * FROM facturas WHERE id = ?', [$id]);
        try {
            self::timbrar($f, $emisor, $conceptos, $cfg);
        } catch (\Throwable $e) {
            Db::ejecutar('DELETE FROM factura_global_pagos WHERE factura_id = ?', [$id]);
            Db::ejecutar('DELETE FROM facturas WHERE id = ? AND estado = "pendiente"', [$id]);
            throw $e instanceof ErrorApi ? $e : new ErrorApi('No se pudo timbrar la factura global: ' . $e->getMessage(), 502);
        }
        $f = Db::uno('SELECT * FROM facturas WHERE id = ?', [$id]);
        Bitacora::alta($req, 'facturas', $id, ['tipo' => 'global', 'periodo' => $periodo, 'rfc_emisor' => $emisor['rfc'], 'pagos' => count($pagos), 'total' => $f['total'], 'origen' => $origen],
            $emisor['sucursal_id'] ? (int) $emisor['sucursal_id'] : null);
        return $f;
    }

    /**
     * La revisión de cada hora: los primeros 3 días del mes hace sola la global del mes anterior de cada RFC (si está
     * activada). El SAT pide emitirla dentro de las 24 horas siguientes al cierre. @return int cuántas hizo
     */
    public static function globalAutomatica(?string $hoy = null): int
    {
        $cfg = self::config();
        if (($cfg['modo'] ?? 'apagado') === 'apagado' || empty($cfg['global_automatica'])) return 0;
        $hoy ??= date('Y-m-d');
        if ((int) substr($hoy, 8, 2) > 3) return 0;
        $periodo = (new \DateTimeImmutable(substr($hoy, 0, 8) . '01'))->modify('-1 month')->format('Y-m');
        $n = 0;
        foreach (Db::todos('SELECT * FROM emisores_fiscales WHERE activo = 1') as $e) {
            try {
                if (self::globalDe((int) $e['id'], $periodo) || !self::pagosParaGlobal($e, $periodo, $cfg)) continue;
                $req = new Peticion('POST', '/api/facturas/global/automatica', [], [], null, null);
                // Para la bitácora: quien configuró la facturación (o el primer súper admin)
                $uid = $cfg['actualizado_por'] ?? Db::uno('SELECT ur.usuario_id u FROM usuario_roles ur JOIN roles r ON r.id = ur.rol_id WHERE r.nombre = "super_admin" ORDER BY ur.usuario_id LIMIT 1')['u'] ?? null;
                $req->ctx = ['usuario_id' => $uid ? (int) $uid : null, 'rol' => null];
                self::emitirGlobal($req, (int) $e['id'], $periodo);
                $n++;
            } catch (\Throwable $ex) { error_log('Factura global automática ' . $e['rfc'] . " $periodo: " . $ex->getMessage()); }
        }
        return $n;
    }

    /** Cancela ante el SAT (o en prueba, aquí) */
    public static function cancelar(Peticion $req, array $f, string $motivo): array
    {
        if (!isset(self::MOTIVOS[$motivo])) throw new ErrorApi('Motivo: 02 (tiene errores) o 03 (no se llevó a cabo)', 422, ['campo' => 'motivo']);
        if ($f['estado'] === 'cancelada') throw new ErrorApi('Esa factura ya está cancelada', 409);
        if ($f['estado'] !== 'timbrada' && $f['estado'] !== 'cancelando') throw new ErrorApi('Esa factura no se puede cancelar', 409);
        $nuevo = 'cancelada';
        if ($f['origen'] !== 'prueba') {
            $cfg = self::config();
            if ($cfg['modo'] === 'prueba' || $cfg['modo'] === 'apagado' || ($cfg['modo'] === 'real') !== ($f['origen'] === 'real')) {
                throw new ErrorApi('Para cancelar una factura ' . ($f['origen'] === 'real' ? 'real' : 'de sandbox') . ' la facturación debe estar en ese mismo modo', 409);
            }
            $resp = self::cliente($cfg)->cancelar((string) $f['pac_id'], $motivo);
            $st = strtolower((string) ($resp['Status'] ?? $resp['status'] ?? 'canceled'));
            if (str_contains($st, 'pend') || str_contains($st, 'proceso')) $nuevo = 'cancelando';
        }
        Db::ejecutar('UPDATE facturas SET estado = ?, cancelada = NOW(), cancelada_por = ?, motivo_cancelacion = ? WHERE id = ?', [$nuevo, $req->ctx['usuario_id'], $motivo, $f['id']]);
        Bitacora::cambio($req, 'facturas', (int) $f['id'], ['estado' => $f['estado']], ['estado' => $nuevo, 'motivo' => $motivo . ' ' . self::MOTIVOS[$motivo]]);
        return Db::uno('SELECT * FROM facturas WHERE id = ?', [$f['id']]);
    }

    /**
     * PDF o XML de una factura. @return array{nombre: string, tipo: string, base64: string}
     * En modo prueba el "PDF" es una hoja HTML para imprimir (sin validez fiscal).
     */
    public static function documento(array $f, string $formato): array
    {
        $nombre = 'Factura-' . $f['serie'] . $f['folio'] . '-' . substr((string) $f['uuid_sat'], 0, 8);
        if ($formato === 'xml') {
            if (!$f['xml'] && $f['pac_id']) {
                $f['xml'] = self::cliente(self::config())->documento((string) $f['pac_id'], 'xml');
                Db::ejecutar('UPDATE facturas SET xml = ? WHERE id = ?', [$f['xml'], $f['id']]);
            }
            if (!$f['xml']) throw new ErrorApi('Esta factura no tiene XML', 404);
            return ['nombre' => "$nombre.xml", 'tipo' => 'application/xml', 'base64' => base64_encode((string) $f['xml'])];
        }
        if ($f['origen'] === 'prueba') {
            return ['nombre' => "$nombre.html", 'tipo' => 'text/html', 'base64' => base64_encode(self::htmlPrueba($f))];
        }
        $pdf = self::cliente(self::config())->documento((string) $f['pac_id'], 'pdf');
        return ['nombre' => "$nombre.pdf", 'tipo' => 'application/pdf', 'base64' => base64_encode($pdf)];
    }

    /** La fila para pantalla (sin el XML) */
    public static function fila(array $f): array
    {
        unset($f['xml']);
        return $f + ['motivo_texto' => $f['motivo_cancelacion'] ? (self::MOTIVOS[$f['motivo_cancelacion']] ?? $f['motivo_cancelacion']) : null];
    }

    /* ---------------- JSON para Facturama ---------------- */

    private static function json(array $f, array $emisor, array $conceptos, array $cfg): array
    {
        $items = [];
        foreach ($conceptos as $c) {
            $item = ['ProductCode' => $c['clave'], 'UnitCode' => $c['unidad'], 'Unit' => ['H87' => 'Pieza', 'ACT' => 'Actividad'][$c['unidad']] ?? 'Unidad de servicio',
                     'Description' => $c['descripcion'], 'Quantity' => 1, 'UnitPrice' => $c['base'] / 100, 'Subtotal' => $c['base'] / 100,
                     'TaxObject' => $c['iva'] > 0 || ($cfg['iva'] ?? 'incluido') === 'incluido' ? '02' : '01', 'Total' => $c['total'] / 100];
            if (!empty($c['no_id'])) $item['IdentificationNumber'] = (string) $c['no_id'];
            if ($item['TaxObject'] === '02') {
                $item['Taxes'] = [['Name' => 'IVA', 'Rate' => 0.16, 'Base' => $c['base'] / 100, 'Total' => $c['iva'] / 100, 'IsRetention' => false]];
            }
            $items[] = $item;
        }
        $global = $f['tipo'] === 'global'
            ? ['GlobalInformation' => ['Periodicity' => '04', 'Months' => substr((string) $f['periodo'], 5, 2), 'Year' => substr((string) $f['periodo'], 0, 4)]] : [];
        return $global + [
            'NameId' => '1', 'CfdiType' => 'I', 'Currency' => 'MXN', 'Exportation' => '01',
            'Serie' => $f['serie'], 'Folio' => (string) $f['folio'], 'ExpeditionPlace' => $emisor['cp_expedicion'],
            'PaymentForm' => $f['forma_pago'], 'PaymentMethod' => 'PUE',
            'Issuer' => ['Rfc' => $emisor['rfc'], 'Name' => $emisor['razon_social'], 'FiscalRegime' => $emisor['regimen_fiscal']],
            'Receiver' => ['Rfc' => $f['rfc_receptor'], 'Name' => $f['nombre_receptor'], 'CfdiUse' => $f['uso_cfdi'],
                           'FiscalRegime' => $f['regimen_receptor'], 'TaxZipCode' => $f['cp_receptor']],
            'Items' => $items,
        ];
    }

    /* ---------------- Modo prueba ---------------- */

    private static function uuidPrueba(): string
    {
        $h = bin2hex(random_bytes(16));
        $var = dechex((hexdec($h[16]) & 0x3) | 0x8);   // variante RFC 4122
        return strtoupper(sprintf('%s-%s-4%s-%s%s-%s', substr($h, 0, 8), substr($h, 8, 4), substr($h, 13, 3), $var, substr($h, 17, 3), substr($h, 20, 12)));
    }

    /** XML con la forma de un CFDI 4.0, sin sello real (modo prueba: no tiene validez fiscal) */
    private static function xmlPrueba(array $f, array $emisor, array $conceptos, string $uuid, array $cfg): string
    {
        $e = fn($v) => htmlspecialchars((string) $v, ENT_XML1 | ENT_QUOTES, 'UTF-8');
        $p = fn(int $c) => number_format($c / 100, 2, '.', '');
        $fecha = date('Y-m-d\TH:i:s');
        $iva = array_sum(array_column($conceptos, 'iva'));
        $incluido = ($cfg['iva'] ?? 'incluido') === 'incluido';
        $x = '<?xml version="1.0" encoding="UTF-8"?>' . "\n"
           . '<!-- MODO PRUEBA DE DOJO OS: SIN VALIDEZ FISCAL. No se envió a ningún PAC ni al SAT. -->' . "\n"
           . '<cfdi:Comprobante xmlns:cfdi="http://www.sat.gob.mx/cfd/4" xmlns:tfd="http://www.sat.gob.mx/TimbreFiscalDigital" Version="4.0"'
           . ' Serie="' . $e($f['serie']) . '" Folio="' . $e($f['folio']) . '" Fecha="' . $fecha . '" FormaPago="' . $e($f['forma_pago']) . '" MetodoPago="PUE"'
           . ' SubTotal="' . $e($f['subtotal']) . '" Moneda="MXN" Total="' . $e($f['total']) . '" TipoDeComprobante="I" Exportacion="01"'
           . ' LugarExpedicion="' . $e($emisor['cp_expedicion']) . '" NoCertificado="00000000000000000000" Sello="PRUEBA" Certificado="PRUEBA">' . "\n"
           . ($f['tipo'] === 'global' ? '  <cfdi:InformacionGlobal Periodicidad="04" Meses="' . substr((string) $f['periodo'], 5, 2) . '" Año="' . substr((string) $f['periodo'], 0, 4) . '"/>' . "\n" : '')
           . '  <cfdi:Emisor Rfc="' . $e($emisor['rfc']) . '" Nombre="' . $e($emisor['razon_social']) . '" RegimenFiscal="' . $e($emisor['regimen_fiscal']) . '"/>' . "\n"
           . '  <cfdi:Receptor Rfc="' . $e($f['rfc_receptor']) . '" Nombre="' . $e($f['nombre_receptor']) . '" DomicilioFiscalReceptor="' . $e($f['cp_receptor'])
           . '" RegimenFiscalReceptor="' . $e($f['regimen_receptor']) . '" UsoCFDI="' . $e($f['uso_cfdi']) . '"/>' . "\n"
           . "  <cfdi:Conceptos>\n";
        foreach ($conceptos as $c) {
            $x .= '    <cfdi:Concepto ClaveProdServ="' . $e($c['clave']) . '"' . (!empty($c['no_id']) ? ' NoIdentificacion="' . $e($c['no_id']) . '"' : '')
                . ' Cantidad="1" ClaveUnidad="' . $e($c['unidad']) . '" Descripcion="' . $e($c['descripcion'])
                . '" ValorUnitario="' . $p($c['base']) . '" Importe="' . $p($c['base']) . '" ObjetoImp="' . ($incluido ? '02' : '01') . '"';
            $x .= $incluido ? ">\n      <cfdi:Impuestos><cfdi:Traslados><cfdi:Traslado Base=\"" . $p($c['base']) . '" Impuesto="002" TipoFactor="Tasa" TasaOCuota="0.160000" Importe="'
                . $p($c['iva']) . "\"/></cfdi:Traslados></cfdi:Impuestos>\n    </cfdi:Concepto>\n" : "/>\n";
        }
        $x .= "  </cfdi:Conceptos>\n";
        if ($incluido) {
            $x .= '  <cfdi:Impuestos TotalImpuestosTrasladados="' . $p($iva) . '"><cfdi:Traslados><cfdi:Traslado Base="' . $e($f['subtotal'])
                . '" Impuesto="002" TipoFactor="Tasa" TasaOCuota="0.160000" Importe="' . $p($iva) . "\"/></cfdi:Traslados></cfdi:Impuestos>\n";
        }
        $x .= '  <cfdi:Complemento><tfd:TimbreFiscalDigital Version="1.1" UUID="' . $uuid . '" FechaTimbrado="' . $fecha
            . '" RfcProvCertif="PRUEBA" SelloCFD="PRUEBA" NoCertificadoSAT="00000000000000000000" SelloSAT="PRUEBA"/></cfdi:Complemento>' . "\n"
            . "</cfdi:Comprobante>\n";
        return $x;
    }

    /** Hoja imprimible de una factura de prueba */
    private static function htmlPrueba(array $f): string
    {
        $e = fn($v) => htmlspecialchars((string) $v, ENT_QUOTES, 'UTF-8');
        $em = Db::uno('SELECT * FROM emisores_fiscales WHERE id = ?', [$f['emisor_id']]) ?? [];
        $filas = '';
        preg_match_all('/<cfdi:Concepto [^>]*>/', (string) $f['xml'], $tags);
        foreach ($tags[0] as $t) {
            $at = fn($n) => preg_match('/ ' . $n . '="([^"]*)"/', $t, $mm) ? $mm[1] : '';
            $filas .= '<tr><td>' . $at('Descripcion') . ($at('NoIdentificacion') !== '' ? ' · recibo ' . $at('NoIdentificacion') : '') . '</td><td class="n">$' . number_format((float) $at('ValorUnitario'), 2) . '</td></tr>';
        }
        $titulo = $f['tipo'] === 'global' ? 'Factura global ' . $e(self::nombreMes((string) $f['periodo'])) . ' · ' : 'Factura ';
        $mon = fn($v) => '$' . number_format((float) $v, 2);
        $reg = fn($c) => $e($c . ' ' . (self::REGIMENES[$c][0] ?? ''));
        $cancelada = $f['estado'] === 'cancelada' ? '<p class="cancel">CANCELADA</p>' : '';
        return '<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Factura ' . $e($f['serie'] . $f['folio']) . ' (prueba)</title><style>
body{font-family:system-ui,sans-serif;color:#111;max-width:760px;margin:24px auto;padding:0 16px;position:relative}
.marca{position:fixed;top:40%;left:0;right:0;text-align:center;font-size:64px;font-weight:900;color:rgba(220,0,0,.12);transform:rotate(-20deg);pointer-events:none}
h1{font-size:20px;margin:0}table{width:100%;border-collapse:collapse;margin-top:12px}td,th{border-bottom:1px solid #ddd;padding:6px;text-align:left;font-size:14px}
.n{text-align:right;font-variant-numeric:tabular-nums}.caja{border:1px solid #ccc;border-radius:8px;padding:10px 12px;margin-top:12px;font-size:14px}
.aviso{background:#fff3cd;border:1px solid #e0c060;padding:8px 12px;border-radius:8px;font-weight:700;font-size:14px}.cancel{color:#c00;font-weight:900;font-size:22px}
small{color:#555}</style></head><body><div class="marca">SIN VALIDEZ FISCAL</div>
<p class="aviso">Modo prueba: esta factura no se envió al SAT y no tiene validez fiscal.</p>' . $cancelada . '
<h1>' . $titulo . $e($f['serie']) . '-' . $e($f['folio']) . '</h1><small>Folio fiscal (UUID): ' . $e($f['uuid_sat']) . ' · ' . $e($f['fecha_timbrado']) . '</small>
<div class="caja"><b>Emisor:</b> ' . $e($em['razon_social'] ?? '') . ' · RFC ' . $e($em['rfc'] ?? '') . '<br><small>Régimen ' . $reg($em['regimen_fiscal'] ?? '') . ' · Lugar de expedición ' . $e($em['cp_expedicion'] ?? '') . '</small></div>
<div class="caja"><b>Receptor:</b> ' . $e($f['nombre_receptor']) . ' · RFC ' . $e($f['rfc_receptor']) . '<br><small>Régimen ' . $reg($f['regimen_receptor']) . ' · C.P. ' . $e($f['cp_receptor'])
            . ' · Uso ' . $e($f['uso_cfdi'] . ' ' . (self::USOS[$f['uso_cfdi']][0] ?? '')) . '</small></div>
<table><tr><th>Concepto</th><th class="n">Importe</th></tr>' . $filas . '
<tr><td class="n">Subtotal</td><td class="n">' . $mon($f['subtotal']) . '</td></tr><tr><td class="n">IVA 16 %</td><td class="n">' . $mon($f['iva']) . '</td></tr>
<tr><th class="n">Total</th><th class="n">' . $mon($f['total']) . '</th></tr></table>
<p><small>Forma de pago ' . $e($f['forma_pago']) . ' · Método PUE (una sola exhibición) · Moneda MXN</small></p></body></html>';
    }
}
