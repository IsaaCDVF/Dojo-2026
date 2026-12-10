<?php
declare(strict_types=1);
namespace Dojo\Modulos\Pagos\Pasarela;

use Dojo\Modulos\Bitacora\Bitacora;
use Dojo\Modulos\Catalogos\Tarifas;
use Dojo\Modulos\Pagos\EstadoCuenta;
use Dojo\Nucleo\{Db, ErrorApi, Folios, Peticion};

/**
 * Cobro automático de mensualidades con tarjeta (API de Suscripciones de Mercado Pago, /preapproval).
 *
 * - Monto mensual = suma de la mensualidad vigente de cada alumno activo del responsable. Si cambia (alta, baja o
 *   precio nuevo), la revisión de cada hora actualiza la suscripción.
 * - Día de cobro = el día de cobro de sus alumnos (el de su fecha de alta, máximo 28). Si ya debe el mes en curso,
 *   el primer cobro es inmediato.
 * - Cada cuota aprobada se convierte en un pago normal (folio, recibo, corte): paga la mensualidad más vieja pendiente
 *   de cada alumno o, si ya está al corriente, la del mes siguiente. Lo que sobre queda como saldo a favor.
 *   Los recargos de meses vencidos NO se cobran solos (se pagan en caja o en la app).
 * - Modo prueba: todo se simula (autorizar, cobro aprobado o rechazado) sin tarjeta.
 */
final class CobroAutomatico
{
    /** Estados que cuentan como "tiene cobro automático" (uno a la vez por responsable) */
    public const VIGENTES = ['pendiente', 'activo', 'pausado'];

    public static function deResponsable(int $responsableId): ?array
    {
        try {
            return Db::uno('SELECT * FROM cobros_automaticos WHERE responsable_id = ? AND estado IN ("pendiente","activo","pausado") ORDER BY id DESC LIMIT 1', [$responsableId]);
        } catch (\Throwable) { return null; }   // sin el parche 018
    }

    /** ¿Se le va a cobrar solo este mes? (para no mandarle el aviso de "por vencer") */
    public static function activo(int $responsableId): bool
    {
        return (self::deResponsable($responsableId)['estado'] ?? '') === 'activo';
    }

    /**
     * Lo que se cobraría cada mes y a quién cubre.
     * @return array{centavos: int, dia: int, alumnos: list<array{id:int, nombre:string, monto:string}>, debe_mes_actual: bool}
     */
    public static function calcular(int $responsableId): array
    {
        $cMens = EstadoCuenta::concepto('mensualidad');
        $al = Db::todos('SELECT a.id, a.sucursal_id, a.fecha_alta, CONCAT(pe.nombre, " ", pe.apellido_paterno) nombre FROM alumno_responsable ar
                         JOIN alumnos a ON a.id = ar.alumno_id AND a.estado = "activo" JOIN personas pe ON pe.id = a.persona_id
                         WHERE ar.responsable_id = ? AND ar.vigente_hasta IS NULL ORDER BY a.fecha_alta, a.id', [$responsableId]);
        $alumnos = []; $total = 0;
        foreach ($al as $a) {
            $p = $cMens ? Tarifas::precioVigente((int) $cMens['id'], (int) $a['sucursal_id']) : null;
            if ($p === null) continue;
            $c = Tarifas::aCentavos((string) $p);
            $total += $c;
            $alumnos[] = ['id' => (int) $a['id'], 'nombre' => $a['nombre'], 'monto' => Tarifas::aPesos($c), 'fecha_alta' => $a['fecha_alta'], 'sucursal_id' => (int) $a['sucursal_id']];
        }
        $dia = $alumnos ? min(28, (int) date('j', strtotime($alumnos[0]['fecha_alta']))) : 1;
        $debe = false;
        foreach (EstadoCuenta::de($responsableId, null)['adeudos'] as $l) {
            if (str_starts_with($l['clave'], 'mens:') && in_array($l['estado'], ['pendiente', 'vencida'], true)) { $debe = true; break; }
        }
        return ['centavos' => $total, 'dia' => $dia, 'alumnos' => $alumnos, 'debe_mes_actual' => $debe];
    }

    /** Próxima fecha de cobro a partir de hoy para ese día del mes */
    public static function proximaFecha(int $dia, bool $hoySiDebe = false): string
    {
        $hoy = new \DateTimeImmutable('today');
        if ($hoySiDebe) return $hoy->format('Y-m-d');
        $f = $hoy->setDate((int) $hoy->format('Y'), (int) $hoy->format('m'), $dia);
        if ($f <= $hoy) {
            $sig = $hoy->modify('first day of next month');
            $f = $sig->setDate((int) $sig->format('Y'), (int) $sig->format('m'), $dia);
        }
        return $f->format('Y-m-d');
    }

    /**
     * Crea la suscripción. En modo real devuelve la dirección de Mercado Pago donde autoriza su tarjeta.
     * @return array la fila creada
     */
    public static function crear(Peticion $req, int $responsableId, string $email): array
    {
        $cfg = Db::uno('SELECT * FROM pasarela_config WHERE id = 1');
        $modo = $cfg['modo'] ?? 'apagado';
        if ($modo === 'apagado') throw new ErrorApi('El pago en línea no está activo en tu dojo. Pregunta en recepción.', 409);
        if (self::deResponsable($responsableId)) throw new ErrorApi('Ya tienes el cobro automático. Puedes pausarlo o cancelarlo.', 409);
        $x = self::calcular($responsableId);
        if (!$x['alumnos'] || $x['centavos'] <= 0) throw new ErrorApi('No hay mensualidades que cobrar (sin alumnos activos o sin precio de mensualidad)', 422);
        $ref = bin2hex(random_bytes(16));
        $origen = $modo === 'real' ? 'mercadopago' : 'prueba';
        $proximo = self::proximaFecha($x['dia'], $x['debe_mes_actual']);
        $id = Db::insertar('INSERT INTO cobros_automaticos (responsable_id, origen, estado, referencia, payer_email, monto, dia_cobro, proximo_cobro, creado_por)
                            VALUES (?, ?, "pendiente", ?, ?, ?, ?, ?, ?)',
            [$responsableId, $origen, $ref, $email, Tarifas::aPesos($x['centavos']), $x['dia'], $proximo, $req->ctx['usuario_id']]);

        if ($origen === 'mercadopago') {
            $base = rtrim((string) ($cfg['url_publica'] ?? ''), '/');
            if (!str_starts_with($base, 'https://')) {
                Db::ejecutar('UPDATE cobros_automaticos SET estado = "cancelado", cancelado = NOW(), motivo_cancelacion = "sin https" WHERE id = ?', [$id]);
                throw new ErrorApi('Para el cobro automático real el sistema necesita una dirección segura (https). Pide al administrador que la ponga en Configuración → Pagos en línea.', 409);
            }
            $marca = (string) (\Dojo\Modulos\Sistema\MarcaControlador::datos()['nombre'] ?? 'Dojo');
            // Mercado Pago pide que el primer cobro sea en el futuro: si es "hoy", unos minutos después
            $inicio = $proximo === date('Y-m-d') ? date('c', time() + 600) : date('c', strtotime("$proximo 09:00"));
            try {
                $s = (new MercadoPago(PagoEnLineaControlador::token($cfg)))->crearSuscripcion([
                    'reason' => mb_substr("Mensualidad $marca", 0, 60), 'external_reference' => $ref, 'payer_email' => $email,
                    'back_url' => "$base/app/cobro-automatico", 'status' => 'pending',
                    'auto_recurring' => ['frequency' => 1, 'frequency_type' => 'months', 'start_date' => $inicio,
                                         'transaction_amount' => round($x['centavos'] / 100, 2), 'currency_id' => 'MXN'],
                ]);
            } catch (ErrorApi $e) {
                Db::ejecutar('UPDATE cobros_automaticos SET estado = "cancelado", cancelado = NOW(), motivo_cancelacion = ? WHERE id = ?', [mb_substr('Mercado Pago: ' . $e->getMessage(), 0, 120), $id]);
                throw $e;
            }
            Db::ejecutar('UPDATE cobros_automaticos SET preapproval_id = ?, url_autorizar = ? WHERE id = ?', [$s['id'] ?? null, $s['init_point'] ?? null, $id]);
        }
        Bitacora::alta($req, 'cobros_automaticos', $id, ['responsable_id' => $responsableId, 'monto' => Tarifas::aPesos($x['centavos']), 'origen' => $origen]);
        return Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$id]);
    }

    /** Pausar, reanudar o cancelar (en Mercado Pago también) */
    public static function cambiarEstado(Peticion $req, array $c, string $nuevo, ?string $motivo = null): array
    {
        if (!in_array($nuevo, ['activo', 'pausado', 'cancelado'], true)) throw new ErrorApi('Estado no válido', 422, ['campo' => 'estado']);
        if ($c['estado'] === 'cancelado') throw new ErrorApi('Ese cobro automático ya está cancelado', 409);
        if ($nuevo === 'activo' && $c['estado'] !== 'pausado') throw new ErrorApi('Solo se puede reanudar uno pausado', 409);
        if ($nuevo === 'pausado' && $c['estado'] !== 'activo') throw new ErrorApi('Solo se puede pausar uno activo', 409);
        if ($c['origen'] === 'mercadopago' && $c['preapproval_id']) {
            $cfg = Db::uno('SELECT * FROM pasarela_config WHERE id = 1');
            (new MercadoPago(PagoEnLineaControlador::token($cfg)))->actualizarSuscripcion($c['preapproval_id'],
                ['status' => ['activo' => 'authorized', 'pausado' => 'paused', 'cancelado' => 'cancelled'][$nuevo]]);
        }
        Db::ejecutar('UPDATE cobros_automaticos SET estado = ?, actualizado = NOW(), cancelado = IF(? = "cancelado", NOW(), cancelado), motivo_cancelacion = IF(? = "cancelado", ?, motivo_cancelacion),
                      proximo_cobro = IF(? = "activo", ?, proximo_cobro) WHERE id = ?',
            [$nuevo, $nuevo, $nuevo, $motivo, $nuevo, self::proximaFecha((int) $c['dia_cobro']), $c['id']]);
        Bitacora::cambio($req, 'cobros_automaticos', (int) $c['id'], ['estado' => $c['estado']], ['estado' => $nuevo] + ($motivo ? ['motivo' => $motivo] : []));
        return Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']]);
    }

    /**
     * Revisión periódica (cada hora, junto con los avisos): estado de cada suscripción en Mercado Pago, cuotas nuevas
     * (por si el aviso no llegó, p. ej. sin https) y monto al día. @return array conteos
     */
    public static function sincronizar(): array
    {
        $n = ['revisados' => 0, 'cobros' => 0, 'montos' => 0, 'cancelados' => 0];
        try { $lista = Db::todos('SELECT * FROM cobros_automaticos WHERE estado IN ("pendiente","activo","pausado")'); } catch (\Throwable) { return $n; }
        $cfg = Db::uno('SELECT * FROM pasarela_config WHERE id = 1');
        foreach ($lista as $c) {
            $n['revisados']++;
            try {
                if ($c['origen'] === 'mercadopago' && $c['preapproval_id'] && ($cfg['modo'] ?? '') === 'real') {
                    $mp = new MercadoPago(PagoEnLineaControlador::token($cfg));
                    self::aplicarSuscripcion($mp->suscripcion($c['preapproval_id']));
                    foreach ($mp->cuotas($c['preapproval_id']) as $q) if (self::aplicarCuota($q, $mp)) $n['cobros']++;
                    $c = Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']]);
                }
                if ($c['estado'] === 'cancelado' || $c['estado'] === 'pendiente') continue;
                // Modo prueba: el día de cobro se simula un cobro aprobado, como lo haría Mercado Pago
                if ($c['origen'] === 'prueba' && $c['estado'] === 'activo' && $c['proximo_cobro'] && $c['proximo_cobro'] <= date('Y-m-d')) {
                    if (self::simularCobro($c, true)) $n['cobros']++;
                    $c = Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']]);
                }
                // Monto al día: si ya no tiene alumnos activos se cancela; si cambió el precio o los hijos, se ajusta
                $x = self::calcular((int) $c['responsable_id']);
                $req = self::peticionSistema((int) ($c['creado_por'] ?? 0));
                if (!$x['alumnos'] || $x['centavos'] <= 0) { self::cambiarEstado($req, $c, 'cancelado', 'Sin alumnos activos'); $n['cancelados']++; continue; }
                if ($x['centavos'] !== Tarifas::aCentavos((string) $c['monto'])) {
                    if ($c['origen'] === 'mercadopago' && $c['preapproval_id']) {
                        (new MercadoPago(PagoEnLineaControlador::token($cfg)))->actualizarSuscripcion($c['preapproval_id'],
                            ['auto_recurring' => ['transaction_amount' => round($x['centavos'] / 100, 2), 'currency_id' => 'MXN']]);
                    }
                    Db::ejecutar('UPDATE cobros_automaticos SET monto = ?, actualizado = NOW() WHERE id = ?', [Tarifas::aPesos($x['centavos']), $c['id']]);
                    Bitacora::cambio($req, 'cobros_automaticos', (int) $c['id'], ['monto' => $c['monto']], ['monto' => Tarifas::aPesos($x['centavos'])]);
                    $n['montos']++;
                }
            } catch (\Throwable $e) { error_log('Cobro automático ' . $c['id'] . ': ' . $e->getMessage()); }
        }
        return $n;
    }

    /** Modo prueba: la persona "autoriza su tarjeta" (en real lo hace en la página de Mercado Pago) */
    public static function simularAutorizacion(array $c): void
    {
        if ($c['origen'] !== 'prueba') throw new ErrorApi('Solo en modo prueba', 409);
        if ($c['estado'] !== 'pendiente') throw new ErrorApi('Ya estaba autorizado', 409);
        Db::ejecutar('UPDATE cobros_automaticos SET estado = "activo", medio = "visa", actualizado = NOW() WHERE id = ?', [$c['id']]);
    }

    /** Modo prueba: un cobro mensual aprobado o rechazado. @return bool si se aplicó un cobro aprobado */
    public static function simularCobro(array $c, bool $aprobado): bool
    {
        if ($c['origen'] !== 'prueba') throw new ErrorApi('Solo en modo prueba', 409);
        if ($c['estado'] !== 'activo') throw new ErrorApi('El cobro automático no está activo', 409);
        $centavos = Tarifas::aCentavos((string) $c['monto']);
        if ($aprobado) {   // un cobro aprobado por fecha de cobro (así repetir la revisión no cobra dos veces)
            return self::registrarCobro($c, 'prueba-' . $c['id'] . '-' . ($c['proximo_cobro'] ?: date('Y-m-d')), null, 'approved', 'accredited', $centavos, 'visa');
        }
        $n = (int) Db::uno('SELECT COUNT(*) n FROM cobros_automaticos_cobros WHERE cobro_automatico_id = ?', [$c['id']])['n'];
        self::registrarCobro($c, 'prueba-' . $c['id'] . '-r' . ($n + 1), null, 'rejected', 'cc_rejected_insufficient_amount', $centavos, 'visa');
        // Como Mercado Pago: después de 3 rechazos seguidos la suscripción se cancela
        $ult = Db::todos('SELECT estado FROM cobros_automaticos_cobros WHERE cobro_automatico_id = ? ORDER BY id DESC LIMIT 3', [$c['id']]);
        if (count($ult) === 3 && !array_diff(array_column($ult, 'estado'), ['rechazado'])) {
            Db::ejecutar('UPDATE cobros_automaticos SET estado = "cancelado", cancelado = NOW(), motivo_cancelacion = "3 cobros rechazados", actualizado = NOW() WHERE id = ?', [$c['id']]);
        }
        return false;
    }

    /** Lo que dice Mercado Pago de la suscripción (status, próxima fecha, tarjeta) */
    public static function aplicarSuscripcion(array $s): void
    {
        $c = Db::uno('SELECT * FROM cobros_automaticos WHERE referencia = ? OR (preapproval_id IS NOT NULL AND preapproval_id = ?)', [(string) ($s['external_reference'] ?? ''), (string) ($s['id'] ?? '')]);
        if (!$c || $c['estado'] === 'cancelado') return;
        $estado = match ((string) ($s['status'] ?? '')) { 'authorized' => 'activo', 'paused' => 'pausado', 'cancelled' => 'cancelado', default => $c['estado'] };
        $prox = !empty($s['next_payment_date']) ? date('Y-m-d', strtotime((string) $s['next_payment_date'])) : $c['proximo_cobro'];
        Db::ejecutar('UPDATE cobros_automaticos SET estado = ?, proximo_cobro = ?, medio = COALESCE(?, medio), actualizado = NOW(),
                      cancelado = IF(? = "cancelado" AND cancelado IS NULL, NOW(), cancelado), motivo_cancelacion = IF(? = "cancelado" AND motivo_cancelacion IS NULL, "Cancelado en Mercado Pago", motivo_cancelacion)
                      WHERE id = ?', [$estado, $prox, $s['payment_method_id'] ?? null, $estado, $estado, $c['id']]);
    }

    /**
     * Una cuota de Mercado Pago (authorized_payment): si ya trae pago, se consulta y se aplica. Se puede llamar varias veces.
     * @return bool si se aplicó un cobro nuevo aprobado
     */
    public static function aplicarCuota(array $q, MercadoPago $mp): bool
    {
        $pagoId = (string) ($q['payment']['id'] ?? '');
        if ($pagoId === '') return false;   // programada, aún sin intento de cobro
        $c = Db::uno('SELECT * FROM cobros_automaticos WHERE preapproval_id = ?', [(string) ($q['preapproval_id'] ?? '')]);
        if (!$c) return false;
        $pago = $mp->pago($pagoId);
        return self::registrarCobro($c, (string) ($q['id'] ?? $pagoId), $pagoId, (string) ($pago['status'] ?? ''), (string) ($pago['status_detail'] ?? ''),
            Tarifas::aCentavos((string) ($pago['transaction_amount'] ?? $q['transaction_amount'] ?? 0)), (string) ($pago['payment_type_id'] ?? ''));
    }

    /**
     * Registra un intento de cobro y, si fue aprobado, lo convierte en pago (folio + mensualidades).
     * @return bool si se aplicó un cobro aprobado nuevo
     */
    public static function registrarCobro(array $c, string $cuotaId, ?string $mpPagoId, string $status, string $detalle, int $centavos, string $medio = ''): bool
    {
        return Db::transaccion(function () use ($c, $cuotaId, $mpPagoId, $status, $detalle, $centavos, $medio) {
            Db::uno('SELECT id FROM cobros_automaticos WHERE id = ? FOR UPDATE', [$c['id']]);
            $prev = Db::uno('SELECT * FROM cobros_automaticos_cobros WHERE mp_cobro_id = ?', [$cuotaId]);
            if ($prev && ($prev['estado'] === 'aprobado' || $prev['estado'] === 'sin_aplicar')) return false;   // ya aplicado
            $estado = $status === 'approved' ? 'aprobado' : (in_array($status, ['pending', 'in_process', 'authorized'], true) ? 'pendiente' : 'rechazado');
            if ($prev) Db::ejecutar('UPDATE cobros_automaticos_cobros SET estado = ?, mp_pago_id = ?, detalle = ?, monto = ?, fecha = NOW() WHERE id = ?', [$estado, $mpPagoId, $detalle ?: null, Tarifas::aPesos($centavos), $prev['id']]);
            else $prev = ['id' => Db::insertar('INSERT INTO cobros_automaticos_cobros (cobro_automatico_id, mp_cobro_id, mp_pago_id, estado, monto, detalle) VALUES (?, ?, ?, ?, ?, ?)',
                    [$c['id'], $cuotaId, $mpPagoId, $estado, Tarifas::aPesos($centavos), $detalle ?: null])];
            if ($estado !== 'aprobado') return false;

            $pagoId = self::pagoDeCobro($c, $centavos, $mpPagoId, $medio);
            if ($pagoId === null) {
                Db::ejecutar('UPDATE cobros_automaticos_cobros SET estado = "sin_aplicar", detalle = "No alcanzó para ninguna mensualidad: revisar en caja" WHERE id = ?', [$prev['id']]);
                return true;
            }
            Db::ejecutar('UPDATE cobros_automaticos_cobros SET pago_id = ? WHERE id = ?', [$pagoId, $prev['id']]);
            // Siguiente cobro: el mismo día del mes siguiente (en modo real lo corrige lo que diga Mercado Pago)
            Db::ejecutar('UPDATE cobros_automaticos SET proximo_cobro = ?, actualizado = NOW(), medio = COALESCE(NULLIF(?, ""), medio) WHERE id = ?',
                [self::proximaFecha((int) $c['dia_cobro']), $medio, $c['id']]);
            return true;
        });
    }

    /**
     * Arma el pago aprobado: por cada alumno activo, su mensualidad más vieja sin pagar o, si está al corriente, la del
     * mes siguiente. Lo que sobre del cobro queda como saldo a favor. @return int|null id del pago (null si no alcanzó)
     */
    private static function pagoDeCobro(array $c, int $centavos, ?string $mpPagoId, string $medio): ?int
    {
        $rid = (int) $c['responsable_id'];
        $cMens = EstadoCuenta::concepto('mensualidad');
        $adeudos = EstadoCuenta::de($rid, null)['adeudos'];
        $lineas = [];
        foreach (self::calcular($rid)['alumnos'] as $a) {
            $pend = array_values(array_filter($adeudos, fn($l) => $l['alumno_id'] === $a['id'] && str_starts_with($l['clave'], 'mens:') && empty($l['en_linea'])));
            usort($pend, fn($x, $y) => strcmp((string) $x['periodo'], (string) $y['periodo']));
            $precio = $a['monto'];
            if ($pend) { $periodo = $pend[0]['periodo']; $precio = $pend[0]['precio'] ?? $precio; }   // un mes atrasado, a su precio de ese mes
            else {   // al corriente: se adelanta el mes siguiente al último pagado (o al actual)
                $ult = Db::uno('SELECT MAX(d.periodo) p FROM pago_detalles d JOIN pagos p ON p.id = d.pago_id WHERE p.estado = "aprobado" AND d.alumno_id = ? AND d.concepto_id = ?', [$a['id'], $cMens['id']])['p'] ?? null;
                $base = max((string) $ult, date('Y-m'));
                $periodo = (new \DateTimeImmutable("$base-01"))->modify('+1 month')->format('Y-m');
            }
            $lineas[] = ['alumno_id' => $a['id'], 'periodo' => $periodo, 'centavos' => Tarifas::aCentavos((string) $precio), 'sucursal_id' => $a['sucursal_id']];
        }
        // Si el cobro no alcanza para todos (cambió el precio y Mercado Pago aún no se entera), se pagan los que alcancen
        $usar = []; $suma = 0;
        foreach ($lineas as $l) { if ($suma + $l['centavos'] <= $centavos) { $usar[] = $l; $suma += $l['centavos']; } }
        if (!$usar) return null;

        $suc = $usar[0]['sucursal_id'];
        $folio = Folios::siguiente($suc, 'recibo');
        $pid = Db::insertar('INSERT INTO pagos (responsable_id, sucursal_id, folio, fecha, metodo, referencia_pasarela, codigo_respuesta, estado, registrado_por) VALUES (?, ?, ?, NOW(), "pasarela", ?, "aprobado", "aprobado", ?)',
            [$rid, $suc, $folio, $mpPagoId, $c['creado_por']]);
        $primera = null;
        foreach ($usar as $l) {
            $did = Db::insertar('INSERT INTO pago_detalles (pago_id, alumno_id, concepto_id, periodo, monto_cobrado, descuento_aplicado) VALUES (?, ?, ?, ?, ?, 0)',
                [$pid, $l['alumno_id'], $cMens['id'], $l['periodo'], Tarifas::aPesos($l['centavos'])]);
            $primera ??= ['id' => $did, 'alumno_id' => $l['alumno_id']];
        }
        Db::insertar('INSERT INTO pagos_en_linea (pago_id, referencia, origen, canal, mp_pago_id, medio, estado_pasarela, actualizado) VALUES (?, ?, ?, "automatico", ?, ?, "approved", NOW())',
            [$pid, bin2hex(random_bytes(16)), $c['origen'], $mpPagoId, $medio ?: null]);
        if ($centavos > $suma) {   // sobró: saldo a favor (ligado a la primera línea de este pago)
            Db::insertar('INSERT INTO saldos_favor (responsable_id, alumno_id, origen_pago_detalle_id, monto, fecha) VALUES (?, ?, ?, ?, NOW())',
                [$rid, $primera['alumno_id'], $primera['id'], Tarifas::aPesos($centavos - $suma)]);
        }
        Bitacora::alta(self::peticionSistema((int) ($c['creado_por'] ?? 0)), 'pagos', $pid,
            ['metodo' => 'cobro automático', 'folio' => $folio, 'total' => Tarifas::aPesos($centavos)] + ($centavos > $suma ? ['saldo_favor' => Tarifas::aPesos($centavos - $suma)] : []), $suc);
        return $pid;
    }

    /** Petición "del sistema" para la bitácora (los cobros llegan solos, sin nadie en pantalla) */
    private static function peticionSistema(int $usuarioId): Peticion
    {
        $req = new Peticion('POST', '/api/cobros-automaticos/sistema', [], [], null, null);
        $req->ctx = ['usuario_id' => $usuarioId ?: null, 'rol' => null];
        return $req;
    }

    /** Historial de cobros de una suscripción */
    public static function historial(int $id, int $limite = 12): array
    {
        return Db::todos('SELECT k.id, k.estado, k.monto, k.detalle, k.fecha, k.pago_id, p.folio FROM cobros_automaticos_cobros k LEFT JOIN pagos p ON p.id = k.pago_id
                          WHERE k.cobro_automatico_id = ? ORDER BY k.fecha DESC, k.id DESC LIMIT ' . $limite, [$id]);
    }
}
