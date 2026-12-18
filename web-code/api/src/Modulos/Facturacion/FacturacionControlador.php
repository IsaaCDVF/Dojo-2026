<?php
declare(strict_types=1);
namespace Dojo\Modulos\Facturacion;

use Dojo\Modulos\Bitacora\Bitacora;
use Dojo\Modulos\Pagos\Pasarela\Llaves;
use Dojo\Nucleo\{Db, ErrorApi, Peticion, Respuesta};

/**
 * Configuración → Facturación (súper admin): modo, cuenta de Facturama, RFC que factura y su sello digital (CSD),
 * y la clave del SAT de cada concepto. La contraseña se guarda cifrada y nunca se devuelve.
 * El CSD (.cer, .key y su contraseña) se manda directo a Facturama: el sistema no lo guarda.
 */
final class FacturacionControlador
{
    /** GET /api/facturacion */
    public function ver(Peticion $req): void
    {
        Respuesta::ok(self::datos());
    }

    /** PUT /api/facturacion {modo?, usuario?, password?, serie?, iva?, clave_sat?, permitir_app?, plazo_dias?, conceptos?: [{id, clave_sat, unidad_sat}]} */
    public function guardar(Peticion $req): void
    {
        $c = $req->cuerpo;
        $antes = Cfdi::config();
        $set = []; $log = [];
        if (array_key_exists('usuario', $c)) { $u = trim((string) $c['usuario']); $set['usuario'] = $u ?: null; $log['usuario'] = $u ?: '(borrado)'; }
        if (array_key_exists('password', $c)) {
            $p = (string) $c['password'];
            $set['password_cifrado'] = $p === '' ? null : Llaves::cifrar($p); $log['password'] = $p === '' ? '(borrada)' : '(nueva)';
        }
        if (array_key_exists('serie', $c)) {
            $s = strtoupper(trim((string) $c['serie']));
            if (!preg_match('/^[A-Z]{1,10}$/', $s)) throw new ErrorApi('La serie son de 1 a 10 letras, por ejemplo F', 422, ['campo' => 'serie']);
            $set['serie'] = $s; $log['serie'] = $s;
        }
        if (array_key_exists('iva', $c)) {
            if (!in_array($c['iva'], ['incluido', 'no_objeto'], true)) throw new ErrorApi('IVA: incluido o no_objeto', 422, ['campo' => 'iva']);
            $set['iva'] = $c['iva']; $log['iva'] = $c['iva'];
        }
        if (array_key_exists('clave_sat', $c)) {
            $k = trim((string) $c['clave_sat']);
            if (!preg_match('/^\d{8}$/', $k)) throw new ErrorApi('La clave de producto o servicio del SAT son 8 números', 422, ['campo' => 'clave_sat']);
            $set['clave_sat'] = $k; $log['clave_sat'] = $k;
        }
        if (array_key_exists('global_automatica', $c)) { $set['global_automatica'] = $c['global_automatica'] ? 1 : 0; $log['global_automatica'] = (bool) $c['global_automatica']; }
        if (array_key_exists('permitir_app', $c)) { $set['permitir_app'] = $c['permitir_app'] ? 1 : 0; $log['permitir_app'] = (bool) $c['permitir_app']; }
        if (array_key_exists('plazo_dias', $c)) {
            $d = (int) $c['plazo_dias'];
            if ($d < 1 || $d > 365) throw new ErrorApi('El plazo va de 1 a 365 días', 422, ['campo' => 'plazo_dias']);
            $set['plazo_dias'] = $d; $log['plazo_dias'] = $d;
        }
        if (array_key_exists('modo', $c)) {
            $m = (string) $c['modo'];
            if (!in_array($m, ['apagado', 'prueba', 'sandbox', 'real'], true)) throw new ErrorApi('Modo: apagado, prueba, sandbox o real', 422, ['campo' => 'modo']);
            $set['modo'] = $m; $log['modo'] = $m;
        }
        $conceptos = [];
        foreach ((array) ($c['conceptos'] ?? []) as $k) {
            $clave = trim((string) ($k['clave_sat'] ?? ''));
            $unidad = strtoupper(trim((string) ($k['unidad_sat'] ?? '')));
            if ($clave !== '' && !preg_match('/^\d{8}$/', $clave)) throw new ErrorApi('La clave del SAT de cada concepto son 8 números', 422, ['campo' => 'conceptos']);
            if ($unidad !== '' && !preg_match('/^[A-Z0-9]{2,3}$/', $unidad)) throw new ErrorApi('La unidad del SAT es una clave como E48 o H87', 422, ['campo' => 'conceptos']);
            $conceptos[(int) $k['id']] = [$clave ?: null, $unidad ?: null];
        }
        if (!$set && !$conceptos) throw new ErrorApi('Nada que cambiar', 422);

        $modo = $set['modo'] ?? $antes['modo'];
        if ($modo === 'sandbox' || $modo === 'real') {
            $usuario = array_key_exists('usuario', $set) ? $set['usuario'] : $antes['usuario'];
            $pass = array_key_exists('password_cifrado', $set) ? $set['password_cifrado'] : $antes['password_cifrado'];
            if (!$usuario || !Llaves::descifrar($pass)) throw new ErrorApi('Para usar Facturama primero pon su usuario y contraseña de la API', 422, ['campo' => 'usuario']);
        }
        if ($modo !== 'apagado' && !Db::uno('SELECT 1 FROM emisores_fiscales WHERE activo = 1 LIMIT 1')) {
            throw new ErrorApi('Primero da de alta el RFC que factura', 422, ['campo' => 'emisores']);
        }
        Db::transaccion(function () use ($req, $set, $log, $antes, $conceptos) {
            if ($set) {
                Db::ejecutar('UPDATE facturacion_config SET ' . implode(', ', array_map(fn($k) => "$k = ?", array_keys($set))) . ', actualizado = NOW(), actualizado_por = ? WHERE id = 1',
                    [...array_values($set), $req->ctx['usuario_id']]);
                $previo = array_intersect_key($antes, $log) + (isset($log['password']) ? ['password' => '(oculta)'] : []);
                Bitacora::cambio($req, 'facturacion_config', 1, $previo, $log);
            }
            foreach ($conceptos as $id => [$clave, $unidad]) {
                $a = Db::uno('SELECT clave_sat, unidad_sat FROM conceptos WHERE id = ?', [$id]);
                if (!$a || ($a['clave_sat'] === $clave && $a['unidad_sat'] === $unidad)) continue;
                Db::ejecutar('UPDATE conceptos SET clave_sat = ?, unidad_sat = ? WHERE id = ?', [$clave, $unidad, $id]);
                Bitacora::cambio($req, 'conceptos', $id, $a, ['clave_sat' => $clave, 'unidad_sat' => $unidad]);
            }
        });
        Respuesta::ok(self::datos());
    }

    /** POST /api/facturacion/probar — entra a Facturama y ve qué RFC tienen sello digital */
    public function probar(Peticion $req): void
    {
        $cfg = Cfdi::config();
        if ($cfg['modo'] === 'prueba' || $cfg['modo'] === 'apagado') throw new ErrorApi('La conexión se prueba en modo sandbox o real (en modo prueba no se usa Facturama)', 409);
        $lista = Cfdi::cliente($cfg)->csds();
        $rfcs = array_values(array_filter(array_map(fn($x) => strtoupper((string) ($x['Rfc'] ?? $x['rfc'] ?? '')), is_array($lista) ? $lista : [])));
        foreach (Db::todos('SELECT id, rfc FROM emisores_fiscales') as $e) {
            Db::ejecutar('UPDATE emisores_fiscales SET csd_cargado = ? WHERE id = ?', [in_array($e['rfc'], $rfcs, true) ? 1 : 0, $e['id']]);
        }
        Respuesta::ok(['ok' => true, 'ambiente' => $cfg['modo'], 'rfcs_con_sello' => $rfcs]);
    }

    /** POST /api/facturacion/emisores {sucursal_id?, rfc, razon_social, regimen_fiscal, cp_expedicion} */
    public function crearEmisor(Peticion $req): void
    {
        $d = self::emisor($req->cuerpo, null);
        $id = Db::insertar('INSERT INTO emisores_fiscales (sucursal_id, rfc, razon_social, regimen_fiscal, cp_expedicion) VALUES (?, ?, ?, ?, ?)',
            [$d['sucursal_id'], $d['rfc'], $d['razon_social'], $d['regimen_fiscal'], $d['cp_expedicion']]);
        Bitacora::alta($req, 'emisores_fiscales', $id, $d);
        Respuesta::ok(self::datos(), 201);
    }

    /** PUT /api/facturacion/emisores/{id} {… , activo?} */
    public function editarEmisor(Peticion $req): void
    {
        $id = (int) $req->params['id'];
        $a = Db::uno('SELECT * FROM emisores_fiscales WHERE id = ?', [$id]);
        if (!$a) throw new ErrorApi('RFC no encontrado', 404);
        $d = self::emisor($req->cuerpo + $a, $id);
        $activo = array_key_exists('activo', $req->cuerpo) ? ($req->cuerpo['activo'] ? 1 : 0) : (int) $a['activo'];
        if (!$activo && Cfdi::modo() !== 'apagado' && !Db::uno('SELECT 1 FROM emisores_fiscales WHERE activo = 1 AND id <> ? LIMIT 1', [$id])) {
            throw new ErrorApi('Es el único RFC que factura: apaga primero la facturación', 409);
        }
        Db::ejecutar('UPDATE emisores_fiscales SET sucursal_id = ?, rfc = ?, razon_social = ?, regimen_fiscal = ?, cp_expedicion = ?, activo = ?, actualizado = NOW(),
                      csd_cargado = IF(rfc = ?, csd_cargado, 0) WHERE id = ?',
            [$d['sucursal_id'], $d['rfc'], $d['razon_social'], $d['regimen_fiscal'], $d['cp_expedicion'], $activo, $d['rfc'], $id]);
        Bitacora::cambio($req, 'emisores_fiscales', $id, array_intersect_key($a, $d + ['activo' => 1]), $d + ['activo' => $activo]);
        Respuesta::ok(self::datos());
    }

    /** POST /api/facturacion/emisores/{id}/csd {cer, key (base64 de los archivos), password} — se manda directo a Facturama */
    public function subirCsd(Peticion $req): void
    {
        $e = Db::uno('SELECT * FROM emisores_fiscales WHERE id = ?', [(int) $req->params['id']]);
        if (!$e) throw new ErrorApi('RFC no encontrado', 404);
        $cfg = Cfdi::config();
        if ($cfg['modo'] !== 'sandbox' && $cfg['modo'] !== 'real') throw new ErrorApi('El sello digital se sube a Facturama: pon la facturación en sandbox o real', 409);
        $cer = preg_replace('/^data:[^,]*,/', '', (string) ($req->cuerpo['cer'] ?? ''));
        $key = preg_replace('/^data:[^,]*,/', '', (string) ($req->cuerpo['key'] ?? ''));
        $pass = (string) ($req->cuerpo['password'] ?? '');
        if (!$cer || base64_decode($cer, true) === false) throw new ErrorApi('Elige el archivo .cer del sello digital', 422, ['campo' => 'cer']);
        if (!$key || base64_decode($key, true) === false) throw new ErrorApi('Elige el archivo .key del sello digital', 422, ['campo' => 'key']);
        if ($pass === '') throw new ErrorApi('Escribe la contraseña de la llave privada del sello', 422, ['campo' => 'password']);
        Cfdi::cliente($cfg)->subirCsd($e['rfc'], $cer, $key, $pass);
        Db::ejecutar('UPDATE emisores_fiscales SET csd_cargado = 1, csd_cargado_en = NOW() WHERE id = ?', [$e['id']]);
        Bitacora::cambio($req, 'emisores_fiscales', (int) $e['id'], ['csd' => $e['csd_cargado'] ? 'cargado' : 'sin cargar'], ['csd' => 'cargado en Facturama (' . $cfg['modo'] . ')']);
        Respuesta::ok(self::datos());
    }

    /* ---------------- Apoyo ---------------- */

    private static function emisor(array $c, ?int $id): array
    {
        $rfc = strtoupper(preg_replace('/[\s-]/', '', (string) ($c['rfc'] ?? '')));
        if (!Cfdi::rfcValido($rfc)) throw new ErrorApi('El RFC no es válido', 422, ['campo' => 'rfc']);
        $nombre = trim(preg_replace('/\s+/', ' ', mb_strtoupper((string) ($c['razon_social'] ?? ''))));
        if (mb_strlen($nombre) < 3) throw new ErrorApi('Escribe la razón social como viene en la constancia de situación fiscal (sin S.A. de C.V.)', 422, ['campo' => 'razon_social']);
        $reg = (string) ($c['regimen_fiscal'] ?? '');
        if (!isset(Cfdi::REGIMENES[$reg]) || $reg === '605' || $reg === '616') throw new ErrorApi('Elige el régimen fiscal del dojo', 422, ['campo' => 'regimen_fiscal']);
        if (!str_contains(Cfdi::REGIMENES[$reg][1], strlen($rfc) === 13 ? 'f' : 'm')) throw new ErrorApi('Ese régimen no corresponde con el tipo de RFC (persona o empresa)', 422, ['campo' => 'regimen_fiscal']);
        $cp = trim((string) ($c['cp_expedicion'] ?? ''));
        if (!preg_match('/^\d{5}$/', $cp)) throw new ErrorApi('El código postal de expedición tiene 5 números', 422, ['campo' => 'cp_expedicion']);
        $suc = isset($c['sucursal_id']) && $c['sucursal_id'] !== '' && $c['sucursal_id'] !== null ? (int) $c['sucursal_id'] : null;
        if ($suc && !Db::uno('SELECT 1 FROM sucursales WHERE id = ?', [$suc])) throw new ErrorApi('Sucursal no encontrada', 422, ['campo' => 'sucursal_id']);
        $dup = Db::uno('SELECT id FROM emisores_fiscales WHERE activo = 1 AND sucursal_id <=> ? AND id <> ?', [$suc, $id ?? 0]);
        if ($dup) throw new ErrorApi($suc ? 'Esa sucursal ya tiene su RFC' : 'Ya hay un RFC para todas las sucursales', 409, ['campo' => 'sucursal_id']);
        return ['sucursal_id' => $suc, 'rfc' => $rfc, 'razon_social' => mb_substr($nombre, 0, 150), 'regimen_fiscal' => $reg, 'cp_expedicion' => $cp];
    }

    private static function datos(): array
    {
        $c = Cfdi::config();
        $pass = Llaves::descifrar($c['password_cifrado'] ?? null);
        return [
            'modo' => $c['modo'], 'usuario' => $c['usuario'], 'tiene_password' => (bool) $pass, 'password_ilegible' => !empty($c['password_cifrado']) && !$pass,
            'serie' => $c['serie'], 'iva' => $c['iva'], 'clave_sat' => $c['clave_sat'], 'permitir_app' => (bool) $c['permitir_app'], 'plazo_dias' => (int) $c['plazo_dias'],
            'global_automatica' => (bool) ($c['global_automatica'] ?? false),
            'actualizado' => $c['actualizado'],
            'emisores' => Db::todos('SELECT e.*, s.nombre sucursal FROM emisores_fiscales e LEFT JOIN sucursales s ON s.id = e.sucursal_id ORDER BY e.activo DESC, e.sucursal_id IS NOT NULL, s.nombre'),
            'conceptos' => Db::todos('SELECT id, nombre, tipo, clave_sat, unidad_sat FROM conceptos ORDER BY id'),
            'regimenes' => array_map(fn($k, $v) => ['clave' => (string) $k, 'nombre' => $v[0], 'tipo' => $v[1]], array_keys(Cfdi::REGIMENES), Cfdi::REGIMENES),
            'mes' => Db::uno('SELECT COUNT(*) n, COALESCE(SUM(total), 0) total FROM facturas WHERE estado IN ("timbrada","cancelando") AND creado >= DATE_FORMAT(CURDATE(), "%Y-%m-01")'),
        ];
    }
}
