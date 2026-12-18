import { useState } from 'react';
import { Ban, CalendarCheck, FileCode2, FileText, Receipt, Search, Users } from 'lucide-react';
import { api, formato } from '../api';
import { useSesion } from '../auth/Sesion';
import { Boton, BotonIcono, Campo, Cargando, Chip, ErrorCaja, Kpi, Pestanas, Selector, Tabla, Tarjeta, Vacio, useAvisos, useConfirmar, useDatos } from '../ui';
import { ESTADO_FACTURA, documento } from './FacturaPago';

// Caja → Facturas: las facturas del periodo, con su recibo. Clic en una fila abre el recibo (ahí se cancela).

const hoy = () => new Date().toLocaleDateString('en-CA');
const inicioMes = () => hoy().slice(0, 8) + '01';

export default function Facturas({ onRecibo }) {
  const { rol, tiene } = useSesion();
  const avisar = useAvisos();
  const confirmar = useConfirmar();
  const [version, setVersion] = useState(0);
  const [periodo, setPeriodo] = useState('');
  const global = rol?.alcance === 'global';
  const [f, setF] = useState({ desde: inicioMes(), hasta: hoy(), estado: '', q: '', sucursal_id: '' });
  const [buscar, setBuscar] = useState('');
  const [error, setError] = useState(null);
  const sucursales = useDatos(() => (global ? api.get('/sucursales') : Promise.resolve([])), [global]);
  const d = useDatos(() => api.get('/facturas', f), [f.desde, f.hasta, f.estado, f.q, f.sucursal_id, version]);
  const r = d.datos?.resumen;
  async function bajar(x, formatoDoc) { setError(null); try { await documento(x.id, formatoDoc); } catch (e) { setError(e); } }
  async function cancelarGlobal(x) {
    if (!(await confirmar({ titulo: `¿Cancelar la factura global ${x.serie}-${x.folio}?`, texto: 'Se cancela ante el SAT con motivo 02 (tiene errores). Sus pagos quedan libres para facturarlos a su nombre o volver a hacer la global.', aceptar: 'Cancelar factura', peligro: true }))) return;
    setError(null);
    try { await api.post(`/facturas/${x.id}/cancelar`, { motivo: '02' }); avisar('Factura global cancelada', 'aviso'); setVersion((v) => v + 1); } catch (e) { setError(e); }
  }

  return (
    <div className="space-y-4">
      <FacturaGlobal version={version} periodo={periodo} setPeriodo={setPeriodo} onCambio={() => setVersion((v) => v + 1)} />
      {r && (
        <div className="grid sm:grid-cols-3 gap-3">
          <Kpi etiqueta="Facturas" valor={r.facturas} detalle="Vigentes en el periodo" icono={Receipt} />
          <Kpi etiqueta="Facturado" valor={formato.dinero(r.total)} detalle="Con IVA" tono="ok" icono={FileText} />
          <Kpi etiqueta="Canceladas" valor={r.canceladas} tono="peligro" icono={FileCode2} />
        </div>
      )}
      <Tarjeta titulo="Facturas" icono={Receipt} cuerpo="p-0"
        subtitulo={d.datos?.modo === 'prueba' ? 'Modo prueba: las facturas no tienen validez fiscal' : d.datos?.modo === 'sandbox' ? 'Sandbox de Facturama: sin validez fiscal' : 'Se hacen desde el recibo de cada pago'}
        >
        <div className="px-5 pt-4"><div className="flex flex-wrap items-end gap-2">
          <Campo type="date" aria-label="Desde" value={f.desde} onChange={(e) => setF({ ...f, desde: e.target.value })} className="w-40" />
          <Campo type="date" aria-label="Hasta" value={f.hasta} onChange={(e) => setF({ ...f, hasta: e.target.value })} className="w-40" />
          <Pestanas valor={f.estado} onCambio={(v) => setF({ ...f, estado: v })} opciones={[{ valor: '', etiqueta: 'Todas' }, { valor: 'vigentes', etiqueta: 'Vigentes' }, { valor: 'canceladas', etiqueta: 'Canceladas' }]} />
          {global && (
            <Selector value={f.sucursal_id} onChange={(e) => setF({ ...f, sucursal_id: e.target.value })} className="w-44" aria-label="Sucursal">
              <option value="">Todas las sucursales</option>
              {(sucursales.datos || []).map((s) => <option key={s.id} value={s.id}>{s.nombre}</option>)}
            </Selector>
          )}
          <form onSubmit={(e) => { e.preventDefault(); setF({ ...f, q: buscar.trim() }); }}>
            <Campo icono={Search} placeholder="RFC, nombre, recibo o UUID" value={buscar} onChange={(e) => setBuscar(e.target.value)} className="w-60" aria-label="Buscar factura" />
          </form>
        </div></div>
        <div className="px-5 pt-3 empty:hidden"><ErrorCaja error={error || d.error} reintentar={d.error ? d.recargar : undefined} /></div>
        {d.cargando && !d.datos ? <Cargando /> : (
          <Tabla filas={d.datos?.facturas} onFila={(x) => x.tipo !== 'global' && onRecibo(x.pago_id)}
            vacio={<Vacio icono={Receipt} titulo="Sin facturas en estas fechas" texto={d.datos?.modo === 'apagado' ? 'La facturación está apagada (Configuración → Facturación).' : 'Para facturar, abre el recibo del pago y presiona Facturar.'} />}
            columnas={[
              { k: 'folio', t: 'Factura', r: (x) => <div><div className="font-mono font-medium">{x.serie}-{x.folio}{x.tipo === 'global' && <span className="ml-2 font-sans text-[12px] text-action">Global</span>}</div><div className="text-[12px] text-muted">{formato.fechaHora(x.creado)}{x.solicitada_en === 'app' ? ' · desde la app' : ''}</div></div> },
              { k: 'cliente', t: 'Cliente', r: (x) => <div><div className="truncate max-w-[260px]">{x.nombre_receptor}</div><div className="text-[12px] text-muted font-mono">{x.rfc_receptor}</div></div> },
              { k: 'recibo', t: 'Recibo', r: (x) => (x.tipo === 'global' ? <span className="text-[13px]">{x.pagos} pagos de {nombreMes(x.periodo)}</span> : <span className="font-mono text-[13px]">{x.recibo}</span>) },
              { k: 'estado', t: 'Estado', r: (x) => <span className="inline-flex gap-1.5"><Chip tono={ESTADO_FACTURA[x.estado]?.[0]}>{ESTADO_FACTURA[x.estado]?.[1]}</Chip>{x.origen !== 'real' && <Chip tono="oro">{x.origen === 'prueba' ? 'Prueba' : 'Sandbox'}</Chip>}</span> },
              { k: 'total', t: 'Total', derecha: true, r: (x) => <span className="font-mono">{formato.dinero(x.total)}</span> },
              { k: 'acc', t: '', r: (x) => (
                <div className="flex justify-end gap-0.5" onClick={(e) => e.stopPropagation()}>
                  <BotonIcono icono={FileText} etiqueta="Ver PDF" onClick={() => bajar(x, 'pdf')} />
                  <BotonIcono icono={FileCode2} etiqueta="Descargar XML" onClick={() => bajar(x, 'xml')} />
                  {x.tipo === 'global' && x.estado === 'timbrada' && tiene('facturas.cancelar') && <BotonIcono icono={Ban} etiqueta="Cancelar factura global" onClick={() => cancelarGlobal(x)} className="hover:!text-danger" />}
                </div>
              ) },
            ]} />
        )}
      </Tarjeta>
    </div>
  );
}

const MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const nombreMes = (p) => (p ? `${MESES[Number(p.slice(5, 7)) - 1]} ${p.slice(0, 4)}` : '');

/** Factura global del mes: los pagos que nadie facturó a su nombre, en una sola factura al público en general */
function FacturaGlobal({ version, periodo, setPeriodo, onCambio }) {
  const d = useDatos(() => api.get('/facturas/global', periodo ? { periodo } : {}), [periodo, version]);
  const avisar = useAvisos();
  const confirmar = useConfirmar();
  const [haciendo, setHaciendo] = useState(null);
  const [error, setError] = useState(null);
  const x = d.datos;
  if (!x || x.modo === 'apagado' || !x.emisores.length) return null;
  const pendiente = x.periodo === x.mes_anterior && x.emisores.some((e) => !e.factura && e.se_puede);

  async function hacer(e) {
    if (!(await confirmar({ titulo: `¿Hacer la factura global de ${x.mes}?`, texto: `${e.pagos} pagos sin factura por ${formato.dinero(e.total)}: la hace ${e.rfc} a PÚBLICO EN GENERAL. Después esos pagos ya no se podrán facturar a nombre de alguien.${x.modo === 'prueba' && x.periodo === new Date().toLocaleDateString('en-CA').slice(0, 7) ? ' (En modo prueba se puede antes de que termine el mes; de verdad, solo meses cerrados.)' : ''}`, aceptar: 'Hacer factura global' }))) return;
    setHaciendo(e.emisor_id); setError(null);
    try { await api.post('/facturas/global', { periodo: x.periodo, emisor_id: e.emisor_id }); avisar('Factura global timbrada'); onCambio(); } catch (ex) { setError(ex); }
    setHaciendo(null);
  }

  return (
    <Tarjeta titulo={`Factura global · ${x.mes}`} icono={Users}
      subtitulo={x.automatica ? 'Se hace sola el día 1 de cada mes con los pagos del mes anterior que nadie facturó.' : 'Los pagos del mes que nadie facturó, en una sola factura al público en general.'}
      acciones={<Campo type="month" aria-label="Mes" value={x.periodo} onChange={(ev) => setPeriodo(ev.target.value)} className="w-44" />}>
      {pendiente && <p className="mb-3 rounded-[10px] bg-warn-bg text-warn px-3 py-2 text-[14px] font-medium">Falta la de {x.mes}. El SAT pide hacerla dentro de las 24 horas siguientes al cierre del mes.</p>}
      <div className="space-y-2">
        {x.emisores.map((e) => (
          <div key={e.emisor_id} className="flex flex-wrap items-center gap-3 rounded-[12px] border border-line px-4 py-3">
            <div className="min-w-[200px] flex-1">
              <div className="font-mono font-medium">{e.rfc}</div>
              <div className="text-[12px] text-muted">{e.sucursal_id ? 'Su sucursal' : 'Todas las sucursales sin RFC propio'}</div>
            </div>
            {e.factura ? (
              <>
                <Chip tono={ESTADO_FACTURA[e.factura.estado]?.[0]}><CalendarCheck className="size-3" />Hecha · {e.factura.serie}-{e.factura.folio}</Chip>
                <span className="text-[13px] text-muted">{e.factura.pagos} pagos · {formato.dinero(e.factura.total)}</span>
                <BotonIcono icono={FileText} etiqueta="Ver factura global" onClick={() => documento(e.factura.id, 'pdf').catch(setError)} />
              </>
            ) : (
              <>
                <span className="text-[14px]">{e.pagos ? <><b>{e.pagos}</b> pagos sin factura · <b>{formato.dinero(e.total)}</b> <span className="text-muted">(IVA {formato.dinero(e.iva)})</span></> : <span className="text-muted">{e.motivo}</span>}</span>
                {e.se_puede && <Boton tam="sm" icono={Receipt} cargando={haciendo === e.emisor_id} onClick={() => hacer(e)} className="ml-auto">Hacer factura global</Boton>}
                {!e.se_puede && e.pagos > 0 && <span className="text-[13px] text-muted ml-auto">{e.motivo}</span>}
              </>
            )}
          </div>
        ))}
      </div>
      <ErrorCaja error={error || d.error} />
    </Tarjeta>
  );
}
