<?php
declare(strict_types=1);
namespace Dojo\Modulos\Pagos\Pasarela;

use Dojo\Modulos\Catalogos\Tarifas;
use Dojo\Nucleo\{Db, ErrorApi, Peticion, Respuesta};
use Dojo\Nucleo\Middleware\Permiso;

/**
 * Cobro automático mensual con tarjeta.
 * App (cualquier responsable con sesión): ver, activar, pausar/reanudar/cancelar y, en modo prueba, simular.
 * Panel (pagos.cobrar): lista por sucursal, pausar/cancelar a petición del papá y simular en modo prueba.
 */
final class CobroAutomaticoControlador
{
    /* ---------------- App ---------------- */

    /** GET /api/app/cobro-automatico — una entrada por cada cuenta (responsable) de quien pregunta */
    public function verApp(Peticion $req): void
    {
        $modo = PagoEnLineaControlador::modo();
        $u = Db::uno('SELECT u.persona_id, u.email FROM usuarios u WHERE u.id = ?', [$req->ctx['usuario_id']]);
        // Correo sugerido: el de sus contactos o el de su usuario (no el interno que se genera para las cuentas de la app)
        $email = Db::uno('SELECT valor FROM contactos WHERE persona_id = ? AND tipo = "email" ORDER BY principal DESC LIMIT 1', [$u['persona_id']])['valor'] ?? null;
        if (!$email && !str_ends_with((string) $u['email'], '.local')) $email = $u['email'];
        $cuentas = [];
        foreach (Db::todos('SELECT id FROM responsables_pago WHERE persona_id = ?', [$u['persona_id']]) as $r) {
            $rid = (int) $r['id'];
            $x = CobroAutomatico::calcular($rid);
            if (!$x['alumnos'] && !CobroAutomatico::deResponsable($rid)) continue;
            $cuentas[] = ['responsable_id' => $rid, 'cobro' => self::fila(CobroAutomatico::deResponsable($rid)),
                          'monto' => Tarifas::aPesos($x['centavos']), 'alumnos' => array_map(fn($a) => ['nombre' => $a['nombre'], 'monto' => $a['monto']], $x['alumnos']),
                          'dia_cobro' => $x['dia'], 'primer_cobro' => CobroAutomatico::proximaFecha($x['dia'], $x['debe_mes_actual'])];
        }
        Respuesta::ok(['modo' => $modo, 'email' => $email, 'cuentas' => $cuentas]);
    }

    /** POST /api/app/cobro-automatico {responsable_id?, email} */
    public function activar(Peticion $req): void
    {
        if (PagoEnLineaControlador::modo() === 'apagado') throw new ErrorApi('El pago en línea no está activo en tu dojo. Pregunta en recepción.', 409);
        $email = trim((string) ($req->cuerpo['email'] ?? ''));
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)) throw new ErrorApi('Escribe el correo de tu cuenta de Mercado Pago', 422, ['campo' => 'email']);
        $rid = $this->miCuenta($req, isset($req->cuerpo['responsable_id']) ? (int) $req->cuerpo['responsable_id'] : null);
        Respuesta::ok(self::fila(CobroAutomatico::crear($req, $rid, $email)), 201);
    }

    /** PUT /api/app/cobro-automatico/{id} {estado: activo|pausado|cancelado} */
    public function cambiarApp(Peticion $req): void
    {
        $c = $this->mio($req, (int) $req->params['id']);
        $estado = (string) ($req->cuerpo['estado'] ?? '');
        // Si nunca autorizó su tarjeta, "cancelar" solo lo quita
        if ($c['estado'] === 'pendiente' && $estado === 'cancelado') {
            Db::ejecutar('UPDATE cobros_automaticos SET estado = "cancelado", cancelado = NOW(), motivo_cancelacion = "No terminó de autorizar", actualizado = NOW() WHERE id = ?', [$c['id']]);
            Respuesta::ok(self::fila(Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']])));
            return;
        }
        Respuesta::ok(self::fila(CobroAutomatico::cambiarEstado($req, $c, $estado, $estado === 'cancelado' ? 'Lo canceló el responsable en la app' : null)));
    }

    /** POST /api/app/cobro-automatico/{id}/prueba {accion: autorizar|aprobado|rechazado} */
    public function pruebaApp(Peticion $req): void
    {
        $this->simular($this->mio($req, (int) $req->params['id']), (string) ($req->cuerpo['accion'] ?? ''));
    }

    /**
     * GET /api/app/cobro-automatico/{id}/revisar — al volver de Mercado Pago: pregunta el estado sin esperar el aviso.
     */
    public function revisarApp(Peticion $req): void
    {
        $c = $this->mio($req, (int) $req->params['id']);
        $cfg = Db::uno('SELECT * FROM pasarela_config WHERE id = 1');
        if ($c['origen'] === 'mercadopago' && $c['preapproval_id'] && ($cfg['modo'] ?? '') === 'real') {
            $mp = new MercadoPago(PagoEnLineaControlador::token($cfg));
            CobroAutomatico::aplicarSuscripcion($mp->suscripcion($c['preapproval_id']));
            foreach ($mp->cuotas($c['preapproval_id']) as $q) CobroAutomatico::aplicarCuota($q, $mp);
        }
        Respuesta::ok(self::fila(Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']])));
    }

    /* ---------------- Panel ---------------- */

    /** GET /api/cobros-automaticos?sucursal_id=&estado= */
    public function listar(Peticion $req): void
    {
        $suc = Permiso::sucursalDe($req) ?? (isset($req->query['sucursal_id']) && $req->query['sucursal_id'] !== '' ? (int) $req->query['sucursal_id'] : null);
        $estado = (string) ($req->query['estado'] ?? 'vigentes');
        $where = $estado === 'todos' ? '1' : ($estado === 'cancelado' ? 'c.estado = "cancelado"' : 'c.estado IN ("pendiente","activo","pausado")');
        $filas = Db::todos('SELECT c.*, CONCAT(pe.nombre, " ", pe.apellido_paterno) nombre,
                                   (SELECT k.valor FROM contactos k WHERE k.persona_id = pe.id AND k.tipo IN ("telefono","whatsapp") ORDER BY k.principal DESC LIMIT 1) telefono,
                                   (SELECT k.estado FROM cobros_automaticos_cobros k WHERE k.cobro_automatico_id = c.id ORDER BY k.id DESC LIMIT 1) ultimo_estado,
                                   (SELECT k.fecha FROM cobros_automaticos_cobros k WHERE k.cobro_automatico_id = c.id ORDER BY k.id DESC LIMIT 1) ultimo_fecha
                            FROM cobros_automaticos c JOIN responsables_pago r ON r.id = c.responsable_id JOIN personas pe ON pe.id = r.persona_id
                            WHERE ' . $where . ($suc ? ' AND EXISTS (SELECT 1 FROM alumno_responsable ar JOIN alumnos a ON a.id = ar.alumno_id
                                    WHERE ar.responsable_id = c.responsable_id AND ar.vigente_hasta IS NULL AND a.sucursal_id = ' . (int) $suc . ')' : '') . '
                            ORDER BY FIELD(c.estado, "activo", "pausado", "pendiente", "cancelado"), c.proximo_cobro, nombre LIMIT 500');
        $out = [];
        foreach ($filas as $f) {
            $al = Db::todos('SELECT CONCAT(pe.nombre, " ", pe.apellido_paterno) n FROM alumno_responsable ar JOIN alumnos a ON a.id = ar.alumno_id AND a.estado = "activo"
                             JOIN personas pe ON pe.id = a.persona_id WHERE ar.responsable_id = ? AND ar.vigente_hasta IS NULL', [$f['responsable_id']]);
            $out[] = self::fila($f, false) + ['nombre' => $f['nombre'], 'telefono' => $f['telefono'], 'alumnos' => array_column($al, 'n'),
                                              'ultimo_estado' => $f['ultimo_estado'], 'ultimo_fecha' => $f['ultimo_fecha']];
        }
        $cuenta = array_count_values(array_column($out, 'estado')) + ['activo' => 0, 'pausado' => 0, 'pendiente' => 0, 'cancelado' => 0];
        $mensual = array_sum(array_map(fn($f) => $f['estado'] === 'activo' ? Tarifas::aCentavos($f['monto']) : 0, $out));
        Respuesta::ok(['modo' => PagoEnLineaControlador::modo(), 'resumen' => $cuenta + ['mensual' => Tarifas::aPesos($mensual)], 'cobros' => $out]);
    }

    /** GET /api/cobros-automaticos/{id} — con su historial de cobros */
    public function ver(Peticion $req): void
    {
        $c = $this->delPanel($req, (int) $req->params['id']);
        Respuesta::ok(self::fila($c));
    }

    /** PUT /api/cobros-automaticos/{id} {estado, motivo?} — p. ej. el papá lo pide en recepción */
    public function cambiar(Peticion $req): void
    {
        $c = $this->delPanel($req, (int) $req->params['id']);
        $estado = (string) ($req->cuerpo['estado'] ?? '');
        $motivo = trim((string) ($req->cuerpo['motivo'] ?? '')) ?: null;
        if ($c['estado'] === 'pendiente' && $estado === 'cancelado') {
            Db::ejecutar('UPDATE cobros_automaticos SET estado = "cancelado", cancelado = NOW(), motivo_cancelacion = ?, actualizado = NOW() WHERE id = ?', [$motivo ?? 'Cancelado en recepción', $c['id']]);
            Respuesta::ok(self::fila(Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']])));
            return;
        }
        Respuesta::ok(self::fila(CobroAutomatico::cambiarEstado($req, $c, $estado, $estado === 'cancelado' ? ($motivo ?? 'Cancelado en recepción') : $motivo)));
    }

    /** POST /api/cobros-automaticos/{id}/prueba {accion} */
    public function prueba(Peticion $req): void
    {
        $this->simular($this->delPanel($req, (int) $req->params['id']), (string) ($req->cuerpo['accion'] ?? ''));
    }

    /* ---------------- Aviso de Mercado Pago ---------------- */

    /** Lo llama PagoEnLineaControlador::aviso para los temas de suscripciones */
    public static function aviso(string $tipo, string $dataId, array $cfg): bool
    {
        $mp = new MercadoPago(PagoEnLineaControlador::token($cfg));
        if ($tipo === 'subscription_preapproval') {
            CobroAutomatico::aplicarSuscripcion($mp->suscripcion($dataId));
            return true;
        }
        if ($tipo === 'subscription_authorized_payment') return CobroAutomatico::aplicarCuota($mp->cuota($dataId), $mp);
        return false;
    }

    /* ---------------- Apoyo ---------------- */

    private function simular(array $c, string $accion): void
    {
        if (PagoEnLineaControlador::modo() !== 'prueba' || $c['origen'] !== 'prueba') throw new ErrorApi('Esto solo existe en modo prueba', 409);
        match ($accion) {
            'autorizar' => CobroAutomatico::simularAutorizacion($c),
            'aprobado'  => CobroAutomatico::simularCobro($c, true) ?: throw new ErrorApi('Ese cobro ya se había hecho (uno por fecha de cobro)', 409),
            'rechazado' => CobroAutomatico::simularCobro($c, false),
            default     => throw new ErrorApi('Acción no válida', 422, ['campo' => 'accion']),
        };
        Respuesta::ok(self::fila(Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$c['id']])));
    }

    /** La fila para la pantalla (sin datos internos) */
    private static function fila(?array $c, bool $conHistorial = true): ?array
    {
        if (!$c) return null;
        $f = ['id' => (int) $c['id'], 'responsable_id' => (int) $c['responsable_id'], 'origen' => $c['origen'], 'estado' => $c['estado'],
              'monto' => $c['monto'], 'dia_cobro' => (int) $c['dia_cobro'], 'proximo_cobro' => $c['proximo_cobro'], 'medio' => $c['medio'],
              'payer_email' => $c['payer_email'], 'url_autorizar' => $c['estado'] === 'pendiente' ? $c['url_autorizar'] : null,
              'creado' => $c['creado'], 'cancelado' => $c['cancelado'], 'motivo_cancelacion' => $c['motivo_cancelacion']];
        if ($conHistorial) $f['historial'] = CobroAutomatico::historial((int) $c['id']);
        return $f;
    }

    /** Responsable de quien pregunta (si tiene varias cuentas y no dijo cuál, la primera con alumnos) */
    private function miCuenta(Peticion $req, ?int $rid): int
    {
        $pid = (int) Db::uno('SELECT persona_id FROM usuarios WHERE id = ?', [$req->ctx['usuario_id']])['persona_id'];
        $mias = array_map('intval', array_column(Db::todos('SELECT id FROM responsables_pago WHERE persona_id = ? ORDER BY id', [$pid]), 'id'));
        if ($rid !== null) {
            if (!in_array($rid, $mias, true)) throw new ErrorApi('Esa cuenta no es tuya', 403);
            return $rid;
        }
        foreach ($mias as $m) if (CobroAutomatico::calcular($m)['alumnos']) return $m;
        throw new ErrorApi('No tienes alumnos activos a tu cargo', 422);
    }

    private function mio(Peticion $req, int $id): array
    {
        $c = Db::uno('SELECT c.* FROM cobros_automaticos c JOIN responsables_pago r ON r.id = c.responsable_id JOIN usuarios u ON u.persona_id = r.persona_id
                      WHERE c.id = ? AND u.id = ?', [$id, $req->ctx['usuario_id']]);
        if (!$c) throw new ErrorApi('Cobro automático no encontrado', 404);
        return $c;
    }

    private function delPanel(Peticion $req, int $id): array
    {
        $c = Db::uno('SELECT * FROM cobros_automaticos WHERE id = ?', [$id]);
        if (!$c) throw new ErrorApi('Cobro automático no encontrado', 404);
        Permiso::exigirResponsable($req, (int) $c['responsable_id']);
        // Recepción y admin de sucursal: solo cuentas con algún alumno de su sucursal
        $suc = Permiso::sucursalDe($req);
        if ($suc && !Db::uno('SELECT 1 FROM alumno_responsable ar JOIN alumnos a ON a.id = ar.alumno_id WHERE ar.responsable_id = ? AND a.sucursal_id = ? LIMIT 1', [$c['responsable_id'], $suc])) {
            throw new ErrorApi('Esa cuenta es de otra sucursal', 403);
        }
        return $c;
    }
}
