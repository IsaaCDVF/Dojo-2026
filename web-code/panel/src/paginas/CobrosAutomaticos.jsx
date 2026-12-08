import { useState } from 'react';
import { CalendarClock, CircleDollarSign, FlaskConical, Pause, Play, Wallet, XCircle } from 'lucide-react';
import { api, formato } from '../api';
import { useSesion } from '../auth/Sesion';
import { BotonIcono, Cargando, Chip, ErrorCaja, Kpi, Pestanas, Selector, Tabla, Tarjeta, Vacio, useAvisos, useConfirmar, useDatos } from '../ui';

// Caja → Cobro automático: quién tiene la mensualidad con cargo automático a su tarjeta (Mercado Pago), cuánto y cuándo.
// Recepción puede pausarlo o cancelarlo cuando el papá lo pide en mostrador. En modo prueba se pueden simular cobros.

export const ESTADO_AUTO = { activo: ['ok', 'Activo'], pausado: ['info', 'En pausa'], pendiente: ['oro', 'Sin autorizar'], cancelado: ['peligro', 'Cancelado'] };
const ULTIMO = { aprobado: ['ok', 'Cobrado'], rechazado: ['peligro', 'Rechazado'], pendiente: ['oro', 'En proceso'], sin_aplicar: ['aviso', 'Revisar'] };

export default function CobrosAutomaticos({ onElegir }) {
  const { rol } = useSesion();
  const global = rol?.alcance === 'global';
  const [estado, setEstado] = useState('vigentes');
  const [suc, setSuc] = useState('');
  const [haciendo, setHaciendo] = useState('');
  const [error, setError] = useState(null);
  const avisar = useAvisos();
  const confirmar = useConfirmar();
  const sucursales = useDatos(() => (global ? api.get('/sucursales') : Promise.resolve([])), [global]);
  const d = useDatos(() => api.get('/cobros-automaticos', { estado, sucursal_id: suc }), [estado, suc]);
  const r = d.datos?.resumen;
  const prueba = d.datos?.modo === 'prueba';

  async function cambiar(c, nuevo) {
    if (nuevo === 'cancelado' && !(await confirmar({ titulo: `¿Cancelar el cobro automático de ${c.nombre}?`, texto: 'Ya no se le cobrará la mensualidad sola; tendrá que pagar en caja o en la app. Puede volver a activarlo desde su app.', aceptar: 'Sí, cancelar', peligro: true }))) return;
    setHaciendo(`${c.id}:${nuevo}`); setError(null);
    try {
      await api.put(`/cobros-automaticos/${c.id}`, { estado: nuevo, motivo: nuevo === 'cancelado' ? 'Lo pidió en recepción' : undefined });
      avisar(nuevo === 'cancelado' ? 'Cobro automático cancelado' : nuevo === 'pausado' ? 'Cobro automático en pausa' : 'Cobro automático reanudado');
      d.recargar();
    } catch (e) { setError(e); }
    setHaciendo('');
  }
  async function simular(c, accion) {
    setHaciendo(`${c.id}:${accion}`); setError(null);
    try { await api.post(`/cobros-automaticos/${c.id}/prueba`, { accion }); avisar(accion === 'aprobado' ? 'Cobro simulado: ya entró como pago con recibo' : 'Rechazo simulado'); d.recargar(); } catch (e) { setError(e); }
    setHaciendo('');
  }

  return (
    <div className="space-y-4">
      {r && (
        <div className="grid sm:grid-cols-2 xl:grid-cols-4 gap-3">
          <Kpi etiqueta="Con cobro automático" valor={r.activo} detalle="Se cobra sola la mensualidad" tono="ok" icono={CalendarClock} />
          <Kpi etiqueta="Cada mes" valor={formato.dinero(r.mensual)} detalle="Suma de los activos" icono={CircleDollarSign} />
          <Kpi etiqueta="En pausa" valor={r.pausado} tono="oro" icono={Pause} />
          <Kpi etiqueta="Sin autorizar" valor={r.pendiente} detalle="No terminaron en Mercado Pago" tono="peligro" icono={Wallet} />
        </div>
      )}
      <Tarjeta titulo="Cobro automático con tarjeta" icono={CalendarClock} cuerpo="p-0"
        subtitulo={prueba ? 'Modo prueba: no se cobra nada. Usa los botones para simular un cobro.' : 'El papá lo activa desde su app. Cada cobro aprobado entra solo como pago con recibo.'}
        acciones={<div className="flex flex-wrap gap-2">
          <Pestanas valor={estado} onCambio={setEstado} opciones={[{ valor: 'vigentes', etiqueta: 'Vigentes' }, { valor: 'cancelado', etiqueta: 'Cancelados' }]} />
          {global && (
            <Selector value={suc} onChange={(ev) => setSuc(ev.target.value)} className="w-48" aria-label="Sucursal">
              <option value="">Todas las sucursales</option>
              {(sucursales.datos || []).map((s) => <option key={s.id} value={s.id}>{s.nombre}</option>)}
            </Selector>
          )}
        </div>}>
        <div className="px-5 pt-3 empty:hidden"><ErrorCaja error={error || d.error} reintentar={d.error ? d.recargar : undefined} /></div>
        {d.cargando && !d.datos ? <Cargando /> : (
          <Tabla filas={d.datos?.cobros} onFila={(c) => onElegir(String(c.responsable_id))}
            vacio={<Vacio icono={CalendarClock} titulo={estado === 'cancelado' ? 'Ninguno cancelado' : 'Nadie lo tiene todavía'}
              texto={estado === 'cancelado' ? '' : d.datos?.modo === 'apagado' ? 'Primero hay que activar Pagos en línea (Configuración).' : 'Los papás lo activan en la app: Pagos → Cobro automático.'} />}
            columnas={[
              { k: 'nombre', t: 'Responsable', r: (c) => <div><div className="font-medium">{c.nombre}</div><div className="text-[12px] text-muted truncate max-w-[260px]">{c.alumnos.join(', ') || 'Sin alumnos activos'}</div></div> },
              { k: 'estado', t: 'Estado', r: (c) => <Chip tono={ESTADO_AUTO[c.estado][0]}>{ESTADO_AUTO[c.estado][1]}</Chip> },
              { k: 'proximo_cobro', t: 'Próximo cobro', r: (c) => (c.estado === 'activo' ? formato.fecha(c.proximo_cobro) : c.estado === 'cancelado' ? <span className="text-muted text-[13px]">{c.motivo_cancelacion}</span> : '—') },
              { k: 'ultimo_estado', t: 'Último cobro', r: (c) => (c.ultimo_estado ? <span className="inline-flex items-center gap-2"><Chip tono={ULTIMO[c.ultimo_estado][0]}>{ULTIMO[c.ultimo_estado][1]}</Chip><span className="text-[12px] text-muted">{formato.fecha(c.ultimo_fecha)}</span></span> : <span className="text-muted">—</span>) },
              { k: 'monto', t: 'Cada mes', derecha: true, r: (c) => <span className="font-mono">{formato.dinero(c.monto)}</span> },
              { k: 'acciones', t: '', r: (c) => c.estado !== 'cancelado' && (
                <div className="flex justify-end gap-0.5" onClick={(ev) => ev.stopPropagation()}>
                  {prueba && c.estado === 'activo' && <BotonIcono icono={FlaskConical} etiqueta="Simular cobro aprobado (prueba)" onClick={() => simular(c, 'aprobado')} disabled={!!haciendo} />}
                  {c.estado === 'activo' && <BotonIcono icono={Pause} etiqueta="Pausar" onClick={() => cambiar(c, 'pausado')} disabled={!!haciendo} />}
                  {c.estado === 'pausado' && <BotonIcono icono={Play} etiqueta="Reanudar" onClick={() => cambiar(c, 'activo')} disabled={!!haciendo} />}
                  <BotonIcono icono={XCircle} etiqueta="Cancelar" onClick={() => cambiar(c, 'cancelado')} disabled={!!haciendo} className="hover:!text-danger" />
                </div>
              ) },
            ]} />
        )}
      </Tarjeta>
    </div>
  );
}
