<?php
declare(strict_types=1);
namespace Dojo\Modulos\Facturacion;

use Dojo\Nucleo\{Db, ErrorApi, Peticion, Respuesta};
use Dojo\Nucleo\Middleware\Permiso;

/**
 * Facturas de los pagos.
 * Panel (recepción, admin): facturar un recibo, lista de facturas, descargar PDF/XML, cancelar (facturas.cancelar).
 * App (papá o mamá): sus pagos facturables, sus datos fiscales, pedir la factura y descargarla.
 */
final class FacturasControlador
{
    /* ---------------- Panel ---------------- */

    /** GET /api/facturas?desde=&hasta=&estado=&sucursal_id=&q= */
    public function listar(Peticion $req): void
    {
        $suc = Permiso::sucursalDe($req) ?? (($req->query['sucursal_id'] ?? '') !== '' ? (int) $req->query['sucursal_id'] : null);
        $desde = (string) ($req->query['desde'] ?? date('Y-m-01'));
        $hasta = (string) ($req->query['hasta'] ?? date('Y-m-d'));
        if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $desde) || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $hasta)) throw new ErrorApi('Fechas no válidas', 422);
        $w = ['f.creado >= ?', 'f.creado < DATE_ADD(?, INTERVAL 1 DAY)', 'f.estado <> "pendiente"']; $p = [$desde, $hasta];
        if ($suc) { $w[] = 'pg.sucursal_id = ?'; $p[] = $suc; }
        $estado = (string) ($req->query['estado'] ?? '');
        if ($estado === 'vigentes') $w[] = 'f.estado IN ("timbrada","cancelando")';
        elseif ($estado === 'canceladas') $w[] = 'f.estado = "cancelada"';
        $q = trim((string) ($req->query['q'] ?? ''));
        if ($q !== '') { $w[] = '(f.rfc_receptor LIKE ? OR f.nombre_receptor LIKE ? OR pg.folio LIKE ? OR f.uuid_sat LIKE ?)'; array_push($p, "%$q%", "%$q%", "%$q%", "$q%"); }
        $filas = Db::todos('SELECT f.id, f.pago_id, f.estado, f.origen, f.serie, f.folio, f.uuid_sat, f.rfc_receptor, f.nombre_receptor, f.uso_cfdi, f.forma_pago,
                                   f.subtotal, f.iva, f.total, f.solicitada_en, f.creado, f.fecha_timbrado, f.cancelada, f.motivo_cancelacion,
                                   pg.folio recibo, s.nombre sucursal, e.rfc rfc_emisor
                            FROM facturas f JOIN pagos pg ON pg.id = f.pago_id JOIN sucursales s ON s.id = pg.sucursal_id
                            LEFT JOIN emisores_fiscales e ON e.id = f.emisor_id
                            WHERE ' . implode(' AND ', $w) . ' ORDER BY f.creado DESC, f.id DESC LIMIT 500', $p);
        $vig = array_filter($filas, fn($f) => $f['estado'] !== 'cancelada');
        Respuesta::ok(['modo' => Cfdi::modo(), 'resumen' => ['facturas' => count($vig), 'total' => number_format(array_sum(array_map(fn($f) => (float) $f['total'], $vig)), 2, '.', ''),
                       'canceladas' => count($filas) - count($vig)], 'facturas' => array_map([Cfdi::class, 'fila'], $filas)]);
    }

    /** GET /api/facturas/pago/{id} — lo que hace falta para facturar ese recibo (o su factura si ya tiene) */
    public function dePago(Peticion $req): void
    {
        $pago = $this->pago($req, (int) $req->params['id']);
        Respuesta::ok(self::paraFacturar($pago));
    }

    /** POST /api/facturas {pago_id, rfc, razon_social, regimen_fiscal, cp_fiscal, uso_cfdi, email?} */
    public function emitir(Peticion $req): void
    {
        $pago = $this->pago($req, (int) ($req->cuerpo['pago_id'] ?? 0));
        Respuesta::ok(Cfdi::fila(Cfdi::emitir($req, (int) $pago['id'], $req->cuerpo, 'caja')), 201);
    }

    /** GET /api/facturas/{id}/{formato} (pdf | xml) → {nombre, tipo, base64} */
    public function documento(Peticion $req): void
    {
        $f = $this->factura($req, (int) $req->params['id']);
        Respuesta::ok(Cfdi::documento($f, self::formato($req)));
    }

    /** POST /api/facturas/{id}/cancelar {motivo: 02|03} */
    public function cancelar(Peticion $req): void
    {
        $f = $this->factura($req, (int) $req->params['id']);
        Respuesta::ok(Cfdi::fila(Cfdi::cancelar($req, $f, (string) ($req->cuerpo['motivo'] ?? ''))));
    }

    /* ---------------- App ---------------- */

    /** GET /api/app/facturas — pagos de sus cuentas (últimos 3 meses) con su factura o si se puede pedir */
    public function verApp(Peticion $req): void
    {
        $cfg = Cfdi::config();
        $cuentas = $this->misCuentas($req);
        $pagos = [];
        if ($cuentas && $cfg['modo'] !== 'apagado') {
            $in = implode(',', array_fill(0, count($cuentas), '?'));
            foreach (Db::todos("SELECT * FROM pagos WHERE responsable_id IN ($in) AND estado = 'aprobado' AND fecha >= DATE_SUB(CURDATE(), INTERVAL 3 MONTH) ORDER BY fecha DESC LIMIT 30", $cuentas) as $pg) {
                $pagos[] = self::paraFacturar($pg, false);
            }
        }
        Respuesta::ok(['modo' => $cfg['modo'], 'permitir_app' => (bool) ($cfg['permitir_app'] ?? false), 'plazo_dias' => (int) ($cfg['plazo_dias'] ?? 30),
                       'perfil' => $cuentas ? Cfdi::perfil($cuentas[0]) : null, 'pagos' => $pagos] + self::catalogos());
    }

    /** POST /api/app/facturas {pago_id, rfc, …} */
    public function emitirApp(Peticion $req): void
    {
        $pago = Db::uno('SELECT * FROM pagos WHERE id = ?', [(int) ($req->cuerpo['pago_id'] ?? 0)]);
        if (!$pago || !in_array((int) $pago['responsable_id'], $this->misCuentas($req), true)) throw new ErrorApi('Pago no encontrado', 404);
        Respuesta::ok(Cfdi::fila(Cfdi::emitir($req, (int) $pago['id'], $req->cuerpo, 'app')), 201);
    }

    /** PUT /api/app/datos-fiscales — guardar sus datos sin facturar todavía */
    public function guardarPerfilApp(Peticion $req): void
    {
        $cuentas = $this->misCuentas($req);
        if (!$cuentas) throw new ErrorApi('No tienes una cuenta de pagos', 404);
        $r = Cfdi::receptor($req->cuerpo);
        foreach ($cuentas as $c) Cfdi::guardarPerfil($c, $r);
        Respuesta::ok($r);
    }

    /** GET /api/app/facturas/{id}/{formato} */
    public function documentoApp(Peticion $req): void
    {
        $f = Db::uno('SELECT f.* FROM facturas f JOIN pagos p ON p.id = f.pago_id WHERE f.id = ?', [(int) $req->params['id']]);
        $pago = $f ? Db::uno('SELECT responsable_id FROM pagos WHERE id = ?', [$f['pago_id']]) : null;
        if (!$f || !in_array((int) ($pago['responsable_id'] ?? 0), $this->misCuentas($req), true) || $f['estado'] === 'pendiente') throw new ErrorApi('Factura no encontrada', 404);
        Respuesta::ok(Cfdi::documento($f, self::formato($req)));
    }

    /* ---------------- Apoyo ---------------- */

    /** Estado de facturación de un pago (para el recibo en caja y para la app) */
    private static function paraFacturar(array $pago, bool $conCatalogos = true): array
    {
        $cfg = Cfdi::config();
        $fac = Db::uno('SELECT * FROM facturas WHERE pago_id = ? AND estado <> "pendiente" ORDER BY id DESC LIMIT 1', [$pago['id']]);
        $motivo = Cfdi::motivoNoFacturable($pago, $cfg);
        if (!$motivo && !Cfdi::emisorPara((int) $pago['sucursal_id'])) $motivo = 'Falta el RFC que factura (Configuración → Facturación)';
        $vista = null;
        if (!$motivo) {
            $c = Cfdi::conceptos((int) $pago['id'], $cfg);
            if (!$c) $motivo = 'Todo el pago fue descuento: no hay nada que facturar';
            else $vista = ['subtotal' => number_format(array_sum(array_column($c, 'base')) / 100, 2, '.', ''), 'iva' => number_format(array_sum(array_column($c, 'iva')) / 100, 2, '.', ''),
                           'total' => number_format(array_sum(array_column($c, 'total')) / 100, 2, '.', ''), 'conceptos' => array_column($c, 'descripcion')];
        }
        $total = Db::uno('SELECT COALESCE(SUM(monto_cobrado - descuento_aplicado), 0) t FROM pago_detalles WHERE pago_id = ?', [$pago['id']])['t'];
        return ['pago_id' => (int) $pago['id'], 'recibo' => $pago['folio'], 'fecha' => $pago['fecha'], 'total_pago' => $total, 'modo' => $cfg['modo'],
                'factura' => $fac ? Cfdi::fila($fac) : null, 'facturable' => $motivo === null, 'motivo' => $motivo, 'vista' => $vista,
                'perfil' => $pago['responsable_id'] ? Cfdi::perfil((int) $pago['responsable_id']) : null] + ($conCatalogos ? self::catalogos() : []);
    }

    private static function catalogos(): array
    {
        return ['regimenes' => array_map(fn($k, $v) => ['clave' => (string) $k, 'nombre' => $v[0], 'tipo' => $v[1]], array_keys(Cfdi::REGIMENES), Cfdi::REGIMENES),
                'usos' => array_map(fn($k, $v) => ['clave' => $k, 'nombre' => $v[0], 'regimenes' => $v[1]], array_keys(Cfdi::USOS), Cfdi::USOS),
                'motivos' => array_map(fn($k, $v) => ['clave' => (string) $k, 'nombre' => $v], array_keys(Cfdi::MOTIVOS), Cfdi::MOTIVOS)];
    }

    private static function formato(Peticion $req): string
    {
        $f = (string) $req->params['formato'];
        if ($f !== 'pdf' && $f !== 'xml') throw new ErrorApi('Formato: pdf o xml', 422);
        return $f;
    }

    private function pago(Peticion $req, int $id): array
    {
        $p = Db::uno('SELECT * FROM pagos WHERE id = ?', [$id]);
        if (!$p) throw new ErrorApi('Pago no encontrado', 404);
        Permiso::exigirSucursal($req, (int) $p['sucursal_id']);
        return $p;
    }

    private function factura(Peticion $req, int $id): array
    {
        $f = Db::uno('SELECT f.*, p.sucursal_id FROM facturas f JOIN pagos p ON p.id = f.pago_id WHERE f.id = ? AND f.estado <> "pendiente"', [$id]);
        if (!$f) throw new ErrorApi('Factura no encontrada', 404);
        Permiso::exigirSucursal($req, (int) $f['sucursal_id']);
        unset($f['sucursal_id']);
        return $f;
    }

    /** @return list<int> responsables (cuentas de pago) de quien tiene la sesión */
    private function misCuentas(Peticion $req): array
    {
        return array_map('intval', array_column(Db::todos('SELECT r.id FROM responsables_pago r JOIN usuarios u ON u.persona_id = r.persona_id WHERE u.id = ? ORDER BY r.id', [$req->ctx['usuario_id']]), 'id'));
    }
}
