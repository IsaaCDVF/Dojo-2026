import { useState } from 'react';
import { FileCode2, FileText, Receipt, Search } from 'lucide-react';
import { api, formato } from '../api';
import { useSesion } from '../auth/Sesion';
import { BotonIcono, Campo, Cargando, Chip, ErrorCaja, Kpi, Pestanas, Selector, Tabla, Tarjeta, Vacio, useDatos } from '../ui';
import { ESTADO_FACTURA, documento } from './FacturaPago';

// Caja → Facturas: las facturas del periodo, con su recibo. Clic en una fila abre el recibo (ahí se cancela).

const hoy = () => new Date().toLocaleDateString('en-CA');
const inicioMes = () => hoy().slice(0, 8) + '01';

export default function Facturas({ onRecibo }) {
  const { rol } = useSesion();
  const global = rol?.alcance === 'global';
  const [f, setF] = useState({ desde: inicioMes(), hasta: hoy(), estado: '', q: '', sucursal_id: '' });
  const [buscar, setBuscar] = useState('');
  const [error, setError] = useState(null);
  const sucursales = useDatos(() => (global ? api.get('/sucursales') : Promise.resolve([])), [global]);
  const d = useDatos(() => api.get('/facturas', f), [f.desde, f.hasta, f.estado, f.q, f.sucursal_id]);
  const r = d.datos?.resumen;
  async function bajar(x, formatoDoc) { setError(null); try { await documento(x.id, formatoDoc); } catch (e) { setError(e); } }

  return (
    <div className="space-y-4">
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
          <Tabla filas={d.datos?.facturas} onFila={(x) => onRecibo(x.pago_id)}
            vacio={<Vacio icono={Receipt} titulo="Sin facturas en estas fechas" texto={d.datos?.modo === 'apagado' ? 'La facturación está apagada (Configuración → Facturación).' : 'Para facturar, abre el recibo del pago y presiona Facturar.'} />}
            columnas={[
              { k: 'folio', t: 'Factura', r: (x) => <div><div className="font-mono font-medium">{x.serie}-{x.folio}</div><div className="text-[12px] text-muted">{formato.fechaHora(x.creado)}{x.solicitada_en === 'app' ? ' · desde la app' : ''}</div></div> },
              { k: 'cliente', t: 'Cliente', r: (x) => <div><div className="truncate max-w-[260px]">{x.nombre_receptor}</div><div className="text-[12px] text-muted font-mono">{x.rfc_receptor}</div></div> },
              { k: 'recibo', t: 'Recibo', r: (x) => <span className="font-mono text-[13px]">{x.recibo}</span> },
              { k: 'estado', t: 'Estado', r: (x) => <span className="inline-flex gap-1.5"><Chip tono={ESTADO_FACTURA[x.estado]?.[0]}>{ESTADO_FACTURA[x.estado]?.[1]}</Chip>{x.origen !== 'real' && <Chip tono="oro">{x.origen === 'prueba' ? 'Prueba' : 'Sandbox'}</Chip>}</span> },
              { k: 'total', t: 'Total', derecha: true, r: (x) => <span className="font-mono">{formato.dinero(x.total)}</span> },
              { k: 'acc', t: '', r: (x) => (
                <div className="flex justify-end gap-0.5" onClick={(e) => e.stopPropagation()}>
                  <BotonIcono icono={FileText} etiqueta="Ver PDF" onClick={() => bajar(x, 'pdf')} />
                  <BotonIcono icono={FileCode2} etiqueta="Descargar XML" onClick={() => bajar(x, 'xml')} />
                </div>
              ) },
            ]} />
        )}
      </Tarjeta>
    </div>
  );
}
