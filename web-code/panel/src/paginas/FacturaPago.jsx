import { useEffect, useState } from 'react';
import { Ban, FileCode2, FileText, Receipt } from 'lucide-react';
import { abrirArchivo, api, formato } from '../api';
import { useSesion } from '../auth/Sesion';
import { Boton, Campo, Chip, ErrorCaja, Selector, useAvisos, useDatos } from '../ui';

// Factura de un pago, dentro del recibo de caja: facturarlo, descargar PDF/XML o cancelarla.

export const ESTADO_FACTURA = { timbrada: ['ok', 'Timbrada'], cancelando: ['oro', 'Cancelación en proceso'], cancelada: ['peligro', 'Cancelada'] };

export async function documento(id, formatoDoc) {
  abrirArchivo(await api.get(`/facturas/${id}/${formatoDoc}`));
}

export default function FacturaPago({ pagoId, onCambio }) {
  const { tiene } = useSesion();
  const avisar = useAvisos();
  const d = useDatos(() => api.get(`/facturas/pago/${pagoId}`), [pagoId]);
  const [form, setForm] = useState(false);
  const [cancelar, setCancelar] = useState(false);
  const [motivo, setMotivo] = useState('02');
  const [enviando, setEnviando] = useState('');
  const [error, setError] = useState(null);
  const x = d.datos;
  if (!x || x.modo === 'apagado') return null;
  const f = x.factura;
  const vigente = f && f.estado !== 'cancelada';

  async function bajar(formatoDoc) {
    setEnviando(formatoDoc); setError(null);
    try { await documento(f.id, formatoDoc); } catch (e) { setError(e); }
    setEnviando('');
  }
  async function hacerCancelacion() {
    setEnviando('cancelar'); setError(null);
    try { await api.post(`/facturas/${f.id}/cancelar`, { motivo }); avisar('Factura cancelada', 'aviso'); setCancelar(false); d.recargar(); onCambio?.(); } catch (e) { setError(e); }
    setEnviando('');
  }

  return (
    <div className="mt-4 rounded-[12px] border border-line p-4 no-imprimir">
      <div className="flex items-center gap-2 font-semibold"><Receipt className="size-4 text-action" />Factura
        {x.modo === 'prueba' && <Chip tono="oro" className="ml-1">Modo prueba</Chip>}
        {x.modo === 'sandbox' && <Chip tono="oro" className="ml-1">Sandbox</Chip>}
        {f && <Chip tono={ESTADO_FACTURA[f.estado]?.[0]} className="ml-auto">{ESTADO_FACTURA[f.estado]?.[1]}</Chip>}
      </div>
      {f && (
        <div className="mt-2 text-[13px] space-y-0.5">
          <div><span className="font-mono font-medium">{f.serie}-{f.folio}</span> · {f.nombre_receptor} · <span className="font-mono">{f.rfc_receptor}</span></div>
          <div className="text-muted font-mono break-all">UUID {f.uuid_sat}</div>
          {f.estado === 'cancelada' && <div className="text-muted">Se canceló {formato.fechaHora(f.cancelada)}: {f.motivo_texto}</div>}
        </div>
      )}
      {vigente && !cancelar && (
        <div className="flex flex-wrap gap-2 mt-3">
          <Boton tam="sm" variante="secundario" icono={FileText} cargando={enviando === 'pdf'} onClick={() => bajar('pdf')}>{f.origen === 'prueba' ? 'Ver factura' : 'PDF'}</Boton>
          <Boton tam="sm" variante="secundario" icono={FileCode2} cargando={enviando === 'xml'} onClick={() => bajar('xml')}>XML</Boton>
          {tiene('facturas.cancelar') && f.estado === 'timbrada' && <Boton tam="sm" variante="peligro" icono={Ban} onClick={() => setCancelar(true)} className="ml-auto">Cancelar factura</Boton>}
        </div>
      )}
      {cancelar && (
        <div className="mt-3 space-y-3 anim-entrar">
          <Selector etiqueta="Motivo de cancelación (SAT)" value={motivo} onChange={(e) => setMotivo(e.target.value)}>
            {x.motivos.map((m) => <option key={m.clave} value={m.clave}>{m.clave} · {m.nombre}</option>)}
          </Selector>
          <p className="text-[13px] text-muted">Si los datos estaban mal, cancela con 02 y vuelve a facturar con los correctos.</p>
          <div className="flex justify-end gap-2">
            <Boton tam="sm" variante="secundario" onClick={() => setCancelar(false)}>Regresar</Boton>
            <Boton tam="sm" variante="peligro" cargando={enviando === 'cancelar'} onClick={hacerCancelacion}>Cancelar ante el SAT</Boton>
          </div>
        </div>
      )}
      {!vigente && x.facturable && tiene('facturas.emitir') && (form
        ? <DatosFiscales datos={x} onCancelar={() => setForm(false)} onListo={() => { setForm(false); d.recargar(); onCambio?.(); avisar('Factura timbrada'); }} />
        : <div className="mt-2 flex items-center gap-3"><p className="text-[13px] text-muted flex-1">Total {formato.dinero(x.vista.total)} (IVA {formato.dinero(x.vista.iva)})</p><Boton tam="sm" icono={Receipt} onClick={() => setForm(true)}>Facturar</Boton></div>)}
      {!vigente && !x.facturable && <p className="text-[13px] text-muted mt-2">{x.motivo}</p>}
      <ErrorCaja error={error} />
    </div>
  );
}

/** Datos fiscales del cliente (los de su constancia) y timbrar */
function DatosFiscales({ datos, onCancelar, onListo }) {
  const p = datos.perfil;
  const [f, setF] = useState({ rfc: p?.rfc || '', razon_social: p?.razon_social || '', regimen_fiscal: p?.regimen_fiscal || '', cp_fiscal: p?.cp_fiscal || '', uso_cfdi: p?.uso_cfdi || 'G03', email: p?.email || '' });
  const [err, setErr] = useState({}); const [error, setError] = useState(null); const [enviando, setEnviando] = useState(false);
  const tipo = f.rfc.length === 13 ? 'f' : f.rfc.length === 12 ? 'm' : null;
  const regimenes = datos.regimenes.filter((r) => !tipo || r.tipo.includes(tipo));
  const usos = datos.usos.filter((u) => !u.regimenes || !f.regimen_fiscal || u.regimenes.includes(f.regimen_fiscal));
  useEffect(() => { if (f.uso_cfdi && !usos.some((u) => u.clave === f.uso_cfdi)) setF((x) => ({ ...x, uso_cfdi: usos[0]?.clave || 'S01' })); }, [f.regimen_fiscal]); // eslint-disable-line react-hooks/exhaustive-deps
  const set = (k) => (e) => setF({ ...f, [k]: e.target.value });
  async function timbrar() {
    setEnviando(true); setErr({}); setError(null);
    try { await api.post('/facturas', { pago_id: datos.pago_id, ...f }); onListo(); }
    catch (ex) { if (ex.detalle?.campo) setErr({ [ex.detalle.campo]: ex.message }); else setError(ex); }
    setEnviando(false);
  }
  return (
    <div className="mt-3 space-y-3 anim-entrar">
      <div className="grid grid-cols-2 gap-3">
        <Campo etiqueta="RFC" value={f.rfc} onChange={(e) => setF({ ...f, rfc: e.target.value.toUpperCase().replace(/[\s-]/g, '') })} error={err.rfc} className="font-mono" autoFocus />
        <Campo etiqueta="C.P. fiscal" value={f.cp_fiscal} onChange={(e) => setF({ ...f, cp_fiscal: e.target.value.replace(/\D/g, '').slice(0, 5) })} error={err.cp_fiscal} inputMode="numeric" />
      </div>
      <Campo etiqueta="Nombre o razón social" value={f.razon_social} onChange={set('razon_social')} error={err.razon_social} ayuda="Como en su constancia de situación fiscal (sin S.A. de C.V.)" />
      <Selector etiqueta="Régimen fiscal" value={f.regimen_fiscal} onChange={set('regimen_fiscal')} error={err.regimen_fiscal}>
        <option value="">Elige…</option>
        {regimenes.map((r) => <option key={r.clave} value={r.clave}>{r.clave} · {r.nombre}</option>)}
      </Selector>
      <div className="grid grid-cols-2 gap-3">
        <Selector etiqueta="Uso de la factura" value={f.uso_cfdi} onChange={set('uso_cfdi')} error={err.uso_cfdi}>
          {usos.map((u) => <option key={u.clave} value={u.clave}>{u.clave} · {u.nombre}</option>)}
        </Selector>
        <Campo etiqueta="Correo (opcional)" type="email" value={f.email} onChange={set('email')} error={err.email} />
      </div>
      <ErrorCaja error={error} />
      <div className="flex justify-end gap-2">
        <Boton tam="sm" variante="secundario" onClick={onCancelar}>Regresar</Boton>
        <Boton tam="sm" icono={Receipt} cargando={enviando} onClick={timbrar}>Timbrar factura</Boton>
      </div>
    </div>
  );
}
