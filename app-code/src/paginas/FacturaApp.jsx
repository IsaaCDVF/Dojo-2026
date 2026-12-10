import { useEffect, useState } from 'react';
import { FileCode2, FileText, Receipt } from 'lucide-react';
import { api, descargarArchivo, formato } from '../api';
import { Boton, Campo, ErrorCaja, Hoja, useDatos } from '../ui';

// Factura de un pago desde la app: pedirla con sus datos fiscales (se guardan para la próxima) y descargarla.

const cx = (...c) => c.filter(Boolean).join(' ');

export default function FacturaApp({ pagoId }) {
  const datos = useDatos(() => api.get('/app/facturas'), [pagoId]);
  const [pedir, setPedir] = useState(false);
  const [bajando, setBajando] = useState('');
  const [error, setError] = useState(null);
  const d = datos.datos;
  const p = d?.pagos?.find((x) => x.pago_id === Number(pagoId));
  if (!d || d.modo === 'apagado' || !p) return null;
  const f = p.factura && p.factura.estado !== 'cancelada' ? p.factura : null;

  async function bajar(formatoDoc) {
    setBajando(formatoDoc); setError(null);
    try { descargarArchivo(await api.get(`/app/facturas/${f.id}/${formatoDoc}`)); } catch (e) { setError(e); }
    setBajando('');
  }

  return (
    <div className="mt-4 rounded-2xl bg-black/5 p-4">
      <div className="flex items-center gap-2 font-black"><Receipt className="size-5" />Factura
        {d.modo !== 'real' && <span className="ml-auto rounded-full bg-amber-100 text-amber-800 px-2.5 py-0.5 text-[11px] font-black">{d.modo === 'prueba' ? 'PRUEBA' : 'SANDBOX'}</span>}
      </div>
      {f ? (
        <>
          <p className="text-[14px] font-semibold opacity-70 mt-1">{f.serie}-{f.folio} · {f.rfc_receptor}{f.estado === 'cancelando' ? ' · cancelación en proceso' : ''}</p>
          <div className="grid grid-cols-2 gap-2 mt-3">
            <button onClick={() => bajar('pdf')} disabled={!!bajando} className="h-12 rounded-2xl bg-[#011c42] text-white font-black text-[14px] inline-flex items-center justify-center gap-2 cursor-pointer disabled:opacity-60">
              <FileText className="size-4" />{bajando === 'pdf' ? 'Bajando…' : 'Factura'}</button>
            <button onClick={() => bajar('xml')} disabled={!!bajando} className="h-12 rounded-2xl bg-black/10 font-black text-[14px] inline-flex items-center justify-center gap-2 cursor-pointer disabled:opacity-60">
              <FileCode2 className="size-4" />{bajando === 'xml' ? 'Bajando…' : 'XML'}</button>
          </div>
        </>
      ) : p.facturable && d.permitir_app ? (
        <>
          <p className="text-[14px] font-semibold opacity-70 mt-1">Puedes pedirla hasta {d.plazo_dias} días después de pagar.</p>
          <button onClick={() => setPedir(true)} className="mt-3 w-full h-12 rounded-2xl bg-[#011c42] text-white font-black text-[15px] cursor-pointer">Pedir factura</button>
        </>
      ) : (
        <p className="text-[14px] font-semibold opacity-70 mt-1">{p.facturable ? 'Tu dojo hace las facturas en recepción: pídela ahí.' : p.motivo}</p>
      )}
      {error && <p className="text-[13px] font-bold text-red-700 mt-2">{error.message}</p>}
      <PedirFactura abierta={pedir} datos={d} pago={p} onCerrar={() => setPedir(false)} onListo={() => { setPedir(false); datos.recargar(); }} />
    </div>
  );
}

function PedirFactura({ abierta, datos, pago, onCerrar, onListo }) {
  const p = datos.perfil;
  const [f, setF] = useState(null);
  const [err, setErr] = useState({}); const [error, setError] = useState(null); const [enviando, setEnviando] = useState(false);
  useEffect(() => {
    if (abierta) setF({ rfc: p?.rfc || '', razon_social: p?.razon_social || '', regimen_fiscal: p?.regimen_fiscal || '', cp_fiscal: p?.cp_fiscal || '', uso_cfdi: p?.uso_cfdi || 'G03', email: p?.email || '' });
    setErr({}); setError(null);
  }, [abierta]); // eslint-disable-line react-hooks/exhaustive-deps
  if (!abierta || !f) return null;
  const tipo = f.rfc.length === 13 ? 'f' : f.rfc.length === 12 ? 'm' : null;
  const regimenes = datos.regimenes.filter((r) => !tipo || r.tipo.includes(tipo));
  const usos = datos.usos.filter((u) => !u.regimenes || !f.regimen_fiscal || u.regimenes.includes(f.regimen_fiscal));
  const uso = usos.some((u) => u.clave === f.uso_cfdi) ? f.uso_cfdi : (usos[0]?.clave || 'S01');
  const set = (k) => (e) => setF({ ...f, [k]: e.target.value });
  async function enviar() {
    setEnviando(true); setErr({}); setError(null);
    try { await api.post('/app/facturas', { pago_id: pago.pago_id, ...f, uso_cfdi: uso }); onListo(); }
    catch (ex) { if (ex.detalle?.campo) setErr({ [ex.detalle.campo]: ex.message }); else setError(ex); }
    setEnviando(false);
  }
  const sel = (error) => cx('w-full h-14 rounded-2xl bg-deep border-2 px-3 text-[16px] font-bold outline-none focus:border-action', error ? 'border-danger' : 'border-line');
  return (
    <Hoja abierta onCerrar={onCerrar} titulo="Pedir factura">
      <div className="space-y-4">
        <p className="text-soft font-bold">Recibo {pago.recibo} · {formato.dinero(pago.vista?.total ?? pago.total_pago)}. Escribe los datos como vienen en tu constancia de situación fiscal.</p>
        <Campo etiqueta="RFC" value={f.rfc} onChange={(e) => setF({ ...f, rfc: e.target.value.toUpperCase().replace(/[\s-]/g, '') })} error={err.rfc} autoCapitalize="characters" autoComplete="off" />
        <Campo etiqueta="Nombre o razón social" value={f.razon_social} onChange={set('razon_social')} error={err.razon_social} ayuda="Sin S.A. de C.V." />
        <label className="block"><span className="etiqueta block mb-1.5">Régimen fiscal</span>
          <select value={f.regimen_fiscal} onChange={set('regimen_fiscal')} className={sel(err.regimen_fiscal)}>
            <option value="">Elige…</option>
            {regimenes.map((r) => <option key={r.clave} value={r.clave}>{r.clave} · {r.nombre}</option>)}
          </select>
          {err.regimen_fiscal && <span className="block mt-1.5 text-[13px] font-bold text-danger">{err.regimen_fiscal}</span>}
        </label>
        <div className="grid grid-cols-2 gap-3">
          <Campo etiqueta="C.P. fiscal" value={f.cp_fiscal} onChange={(e) => setF({ ...f, cp_fiscal: e.target.value.replace(/\D/g, '').slice(0, 5) })} error={err.cp_fiscal} inputMode="numeric" />
          <label className="block"><span className="etiqueta block mb-1.5">Uso</span>
            <select value={uso} onChange={set('uso_cfdi')} className={sel(err.uso_cfdi)}>
              {usos.map((u) => <option key={u.clave} value={u.clave}>{u.clave} · {u.nombre}</option>)}
            </select>
          </label>
        </div>
        <Campo etiqueta="Correo (opcional)" type="email" inputMode="email" value={f.email} onChange={set('email')} error={err.email} ayuda="Para mandártela también por correo" />
        <ErrorCaja error={error} />
        <Boton tono="oro" icono={Receipt} cargando={enviando} onClick={enviar}>Hacer mi factura</Boton>
        <p className="text-[13px] text-muted font-semibold">Tus datos se guardan para la próxima vez.</p>
      </div>
    </Hoja>
  );
}
