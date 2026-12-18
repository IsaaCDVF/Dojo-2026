import { useEffect, useState } from 'react';
import { Building2, Check, CircleOff, ExternalLink, FileBadge, FileCheck2, FlaskConical, KeyRound, Link2, Pencil, Plus, Receipt, ShieldCheck, TestTube2, TriangleAlert, Upload } from 'lucide-react';
import { api, formato } from '../api';
import { Boton, BotonIcono, Campo, Cargando, Chip, Encabezado, ErrorCaja, Modal, Selector, Tabla, Tarjeta, useAvisos, useDatos } from '../ui';

// Configuración → Facturación: modo, cuenta de Facturama (el PAC), RFC que factura y su sello digital, y cómo se arma
// cada factura (serie, IVA, claves del SAT). La contraseña de Facturama se guarda cifrada; el sello digital (CSD)
// se manda directo a Facturama y el sistema no lo guarda.

const cx = (...c) => c.filter(Boolean).join(' ');
const SECRETO = { type: 'text', autoComplete: 'off', spellCheck: false, 'data-lpignore': 'true', 'data-1p-ignore': 'true', style: { WebkitTextSecurity: 'disc' } };
const MODOS = [
  ['apagado', CircleOff, 'Apagado', 'No se hacen facturas.'],
  ['prueba', FlaskConical, 'Modo prueba', 'Todo se simula aquí: factura de mentira, sin validez fiscal. Para enseñar y probar.'],
  ['sandbox', TestTube2, 'Sandbox de Facturama', 'Facturama de pruebas: timbra de verdad pero sin validez. Para revisar antes de facturar en serio.'],
  ['real', FileCheck2, 'Facturar de verdad', 'Facturas válidas ante el SAT. Cada una gasta un folio de tu paquete de Facturama.'],
];

export default function Facturacion() {
  const avisar = useAvisos();
  const datos = useDatos(() => api.get('/facturacion'), []);
  const d = datos.datos;
  const [cuenta, setCuenta] = useState({ usuario: '', password: '' });
  const [opc, setOpc] = useState(null);
  const [err, setErr] = useState({}); const [error, setError] = useState(null);
  const [guardando, setGuardando] = useState(''); const [prueba, setPrueba] = useState(null);
  const [emisor, setEmisor] = useState(null); const [csd, setCsd] = useState(null);
  const sucursales = useDatos(() => api.get('/sucursales'), []);
  useEffect(() => {
    if (!d) return;
    setCuenta((x) => ({ ...x, usuario: d.usuario || '' }));
    setOpc({ serie: d.serie, iva: d.iva, clave_sat: d.clave_sat, plazo_dias: d.plazo_dias, permitir_app: d.permitir_app, global_automatica: d.global_automatica,
             conceptos: d.conceptos.map((c) => ({ id: c.id, nombre: c.nombre, tipo: c.tipo, clave_sat: c.clave_sat || '', unidad_sat: c.unidad_sat || '' })) });
  }, [d]);

  async function guardar(cuerpo, que) {
    setGuardando(que); setErr({}); setError(null);
    try { await api.put('/facturacion', cuerpo); avisar('Guardado'); setCuenta((x) => ({ ...x, password: '' })); datos.recargar(); }
    catch (ex) { if (ex.detalle?.campo && ex.detalle.campo !== 'emisores') setErr({ [ex.detalle.campo]: ex.message }); else setError(ex); }
    finally { setGuardando(''); }
  }
  async function probar() {
    setGuardando('probar'); setPrueba(null);
    try { setPrueba({ ok: true, ...(await api.post('/facturacion/probar')) }); datos.recargar(); } catch (ex) { setPrueba({ ok: false, mensaje: ex.message }); } finally { setGuardando(''); }
  }
  async function activo(e, valor) {
    try { await api.put(`/facturacion/emisores/${e.id}`, { activo: valor }); datos.recargar(); } catch (ex) { setError(ex); }
  }

  if (datos.cargando && !d) return <Cargando />;
  const conPac = d && (d.modo === 'sandbox' || d.modo === 'real');
  return (
    <>
      <Encabezado ruta="Configuración" titulo="Facturación"
        descripcion="Facturas electrónicas (CFDI 4.0) de los pagos: recepción las hace desde el recibo y los papás las pueden pedir en la app. Se timbran con Facturama." />
      <ErrorCaja error={datos.error} reintentar={datos.recargar} />
      {d && opc && (
        <div className="space-y-4">
          <Tarjeta titulo="¿Cómo se facturan los pagos?" icono={Receipt}
            acciones={Number(d.mes?.n) > 0 && <Chip tono="ok">Este mes: {d.mes.n} factura{d.mes.n === '1' ? '' : 's'} · {formato.dinero(d.mes.total)}</Chip>}>
            <div className="grid md:grid-cols-2 xl:grid-cols-4 gap-3">
              {MODOS.map(([k, I, t, s]) => (
                <button key={k} onClick={() => guardar({ modo: k }, 'modo')} disabled={!!guardando} aria-pressed={d.modo === k}
                  className={cx('text-left rounded-[12px] border p-4 cursor-pointer transition-colors', d.modo === k ? 'border-action bg-action/8' : 'border-line hover:border-line-strong')}>
                  <div className="flex items-center gap-2 font-semibold"><I className="size-5 text-action" />{t}{d.modo === k && <Check className="size-4 ml-auto text-action" />}</div>
                  <p className="text-[13px] text-muted mt-1.5">{s}</p>
                </button>
              ))}
            </div>
            {(err.usuario || err.modo) && <p className="text-[13px] text-danger mt-3">{err.usuario || err.modo}</p>}
            <ErrorCaja error={error} />
          </Tarjeta>

          <div className="grid lg:grid-cols-[minmax(0,1fr)_380px] gap-4 items-start">
            <Tarjeta titulo="Quién factura (RFC del dojo)" icono={Building2} cuerpo="p-0"
              subtitulo="Uno para todas las sucursales, o uno propio para la sucursal que tenga otro RFC"
              acciones={<Boton tam="sm" icono={Plus} onClick={() => setEmisor({ sucursal_id: '', rfc: '', razon_social: '', regimen_fiscal: '601', cp_expedicion: '' })}>Agregar RFC</Boton>}>
              <Tabla filas={d.emisores}
                vacio={<p className="p-5 text-muted">Todavía no hay RFC. Agrega el del dojo con los datos de su constancia de situación fiscal.</p>}
                columnas={[
                  { k: 'rfc', t: 'RFC', r: (e) => <div className={cx(!e.activo && 'opacity-50')}><div className="font-mono font-medium">{e.rfc}</div><div className="text-[12px] text-muted truncate max-w-[260px]">{e.razon_social}</div></div> },
                  { k: 'sucursal', t: 'Factura por', r: (e) => e.sucursal || 'Todas las sucursales' },
                  { k: 'regimen_fiscal', t: 'Régimen · C.P.', r: (e) => <span className="text-[13px]">{e.regimen_fiscal} · {e.cp_expedicion}</span> },
                  { k: 'csd', t: 'Sello digital', r: (e) => !e.activo ? <Chip tono="info">Inactivo</Chip> : e.csd_cargado ? <Chip tono="ok">En Facturama</Chip> : <Chip tono={conPac ? 'peligro' : 'info'}>{conPac ? 'Falta subirlo' : 'No hace falta en prueba'}</Chip> },
                  { k: 'acc', t: '', r: (e) => (
                    <div className="flex justify-end gap-0.5">
                      {conPac && e.activo ? <BotonIcono icono={Upload} etiqueta="Subir sello digital (CSD)" onClick={() => setCsd(e)} /> : null}
                      <BotonIcono icono={Pencil} etiqueta="Editar" onClick={() => setEmisor({ ...e, sucursal_id: e.sucursal_id ?? '' })} />
                      <button onClick={() => activo(e, !e.activo)} className="text-[12px] text-muted hover:text-text px-2 cursor-pointer">{e.activo ? 'Desactivar' : 'Activar'}</button>
                    </div>
                  ) },
                ]} />
            </Tarjeta>

            <Tarjeta titulo="Cuenta de Facturama" icono={KeyRound} subtitulo="Usuario y contraseña de la API (la contraseña se guarda cifrada)">
              <div className="space-y-4">
                <Campo etiqueta="Usuario" value={cuenta.usuario} onChange={(e) => setCuenta({ ...cuenta, usuario: e.target.value })} autoComplete="off" error={err.usuario} />
                <Campo etiqueta="Contraseña" {...SECRETO} name="facturama-password" value={cuenta.password} onChange={(e) => setCuenta({ ...cuenta, password: e.target.value })}
                  placeholder={d.tiene_password ? 'Guardada. Escribe otra solo para cambiarla.' : ''}
                  ayuda={d.password_ilegible ? 'No se pudo leer la guardada (cambió la llave del servidor): vuelve a escribirla.' : 'Para el sandbox es la cuenta de pruebas de dev.facturama.mx; para facturar de verdad, la de producción.'} />
                <div className="flex flex-wrap gap-2">
                  <Boton icono={ShieldCheck} cargando={guardando === 'cuenta'} onClick={() => guardar({ usuario: cuenta.usuario, ...(cuenta.password ? { password: cuenta.password } : {}) }, 'cuenta')}>Guardar</Boton>
                  <Boton variante="secundario" icono={Link2} cargando={guardando === 'probar'} onClick={probar} disabled={!conPac || !d.tiene_password}>Probar conexión</Boton>
                </div>
                {prueba && (prueba.ok
                  ? <p className="text-[14px] text-ok flex items-start gap-1.5"><Check className="size-4 mt-0.5 shrink-0" />Conectado ({prueba.ambiente}). RFC con sello: {prueba.rfcs_con_sello.join(', ') || 'ninguno todavía'}.</p>
                  : <p className="text-[14px] text-danger">{prueba.mensaje}</p>)}
                <a href="https://dev.facturama.mx/api/registro" target="_blank" rel="noreferrer" className="text-[13px] text-action inline-flex items-center gap-1">Crear cuenta de pruebas en Facturama <ExternalLink className="size-3.5" /></a>
              </div>
            </Tarjeta>
          </div>

          <Tarjeta titulo="Cómo se arma cada factura" icono={FileBadge} subtitulo="Confirma la clave del SAT y el IVA con tu contador antes de facturar de verdad">
            <div className="grid sm:grid-cols-2 xl:grid-cols-4 gap-4">
              <Campo etiqueta="Serie" value={opc.serie} onChange={(e) => setOpc({ ...opc, serie: e.target.value.toUpperCase() })} error={err.serie} ayuda="Letras, por ejemplo F" />
              <Selector etiqueta="IVA" value={opc.iva} onChange={(e) => setOpc({ ...opc, iva: e.target.value })}>
                <option value="incluido">Los precios ya incluyen IVA 16 % (se desglosa)</option>
                <option value="no_objeto">No se desglosa impuesto (no objeto)</option>
              </Selector>
              <Campo etiqueta="Clave del SAT por omisión" value={opc.clave_sat} onChange={(e) => setOpc({ ...opc, clave_sat: e.target.value.replace(/\D/g, '').slice(0, 8) })} error={err.clave_sat} inputMode="numeric"
                ayuda="01010101 = no existe en el catálogo. Pon la que te diga tu contador." />
              <Campo etiqueta="Días para pedir factura" type="number" min="1" max="365" value={opc.plazo_dias} onChange={(e) => setOpc({ ...opc, plazo_dias: e.target.value })} error={err.plazo_dias} ayuda="Después del pago" />
            </div>
            <label className="flex items-center gap-2 mt-4 text-[14px] cursor-pointer">
              <input type="checkbox" checked={opc.permitir_app} onChange={(e) => setOpc({ ...opc, permitir_app: e.target.checked })} className="size-4 accent-[var(--color-action)]" />
              Los papás pueden pedir su factura desde la app
            </label>
            <label className="flex items-center gap-2 mt-2 text-[14px] cursor-pointer">
              <input type="checkbox" checked={opc.global_automatica} onChange={(e) => setOpc({ ...opc, global_automatica: e.target.checked })} className="size-4 accent-[var(--color-action)]" />
              Hacer sola la factura global (público en general) el día 1 de cada mes
            </label>
            <div className="mt-4 rounded-[12px] border border-line overflow-hidden">
              <div className="grid grid-cols-[1fr_150px_110px] gap-3 px-4 py-2 bg-inset etiqueta"><span>Concepto</span><span>Clave del SAT</span><span>Unidad</span></div>
              {opc.conceptos.map((c, i) => (
                <div key={c.id} className="grid grid-cols-[1fr_150px_110px] gap-3 px-4 py-2 border-t border-line items-center">
                  <span className="text-[14px]">{c.nombre}</span>
                  <input aria-label={`Clave del SAT de ${c.nombre}`} value={c.clave_sat} placeholder={opc.clave_sat} inputMode="numeric"
                    onChange={(e) => setOpc({ ...opc, conceptos: opc.conceptos.map((x, j) => (j === i ? { ...x, clave_sat: e.target.value.replace(/\D/g, '').slice(0, 8) } : x)) })}
                    className="h-9 rounded-md border border-line bg-surface px-2 font-mono text-[13px]" />
                  <input aria-label={`Unidad del SAT de ${c.nombre}`} value={c.unidad_sat} placeholder={c.tipo === 'producto' ? 'H87' : 'E48'}
                    onChange={(e) => setOpc({ ...opc, conceptos: opc.conceptos.map((x, j) => (j === i ? { ...x, unidad_sat: e.target.value.toUpperCase().slice(0, 3) } : x)) })}
                    className="h-9 rounded-md border border-line bg-surface px-2 font-mono text-[13px]" />
                </div>
              ))}
            </div>
            {err.conceptos && <p className="text-[13px] text-danger mt-2">{err.conceptos}</p>}
            <Boton className="mt-4" icono={Check} cargando={guardando === 'opc'}
              onClick={() => guardar({ serie: opc.serie, iva: opc.iva, clave_sat: opc.clave_sat, plazo_dias: Number(opc.plazo_dias), permitir_app: opc.permitir_app, global_automatica: opc.global_automatica,
                conceptos: opc.conceptos.map(({ id, clave_sat, unidad_sat }) => ({ id, clave_sat, unidad_sat })) }, 'opc')}>Guardar</Boton>
          </Tarjeta>

          {d.modo === 'real' && d.emisores.some((e) => e.activo && !e.csd_cargado) && (
            <p className="text-[14px] text-warn flex items-center gap-1.5"><TriangleAlert className="size-4" />Hay un RFC sin sello digital en Facturama: sus facturas no se van a poder timbrar.</p>
          )}
        </div>
      )}
      <EditarEmisor emisor={emisor} sucursales={sucursales.datos || []} regimenes={d?.regimenes || []} onCerrar={() => setEmisor(null)} onListo={() => { setEmisor(null); datos.recargar(); avisar('RFC guardado'); }} />
      <SubirCsd emisor={csd} onCerrar={() => setCsd(null)} onListo={() => { setCsd(null); datos.recargar(); avisar('Sello digital cargado en Facturama'); }} />
    </>
  );
}

function EditarEmisor({ emisor, sucursales, regimenes, onCerrar, onListo }) {
  const [f, setF] = useState(null); const [err, setErr] = useState({}); const [error, setError] = useState(null); const [enviando, setEnviando] = useState(false);
  useEffect(() => { setF(emisor ? { ...emisor } : null); setErr({}); setError(null); }, [emisor]);
  if (!f) return null;
  const tipo = f.rfc.trim().length === 13 ? 'f' : f.rfc.trim().length === 12 ? 'm' : null;
  async function guardar() {
    setEnviando(true); setErr({}); setError(null);
    const cuerpo = { sucursal_id: f.sucursal_id === '' ? null : Number(f.sucursal_id), rfc: f.rfc, razon_social: f.razon_social, regimen_fiscal: f.regimen_fiscal, cp_expedicion: f.cp_expedicion };
    try { await (f.id ? api.put(`/facturacion/emisores/${f.id}`, cuerpo) : api.post('/facturacion/emisores', cuerpo)); onListo(); }
    catch (ex) { if (ex.detalle?.campo) setErr({ [ex.detalle.campo]: ex.message }); else setError(ex); }
    setEnviando(false);
  }
  const set = (k) => (e) => setF({ ...f, [k]: e.target.value });
  return (
    <Modal abierto onCerrar={onCerrar} titulo={f.id ? 'Editar RFC' : 'Agregar RFC que factura'} subtitulo="Con los datos de la constancia de situación fiscal"
      pie={<><Boton variante="secundario" onClick={onCerrar}>Cancelar</Boton><Boton cargando={enviando} onClick={guardar}>Guardar</Boton></>}>
      <div className="space-y-4">
        <Campo etiqueta="RFC" value={f.rfc} onChange={(e) => setF({ ...f, rfc: e.target.value.toUpperCase().replace(/\s/g, '') })} error={err.rfc} className="font-mono" />
        <Campo etiqueta="Razón social" value={f.razon_social} onChange={set('razon_social')} error={err.razon_social} ayuda="Tal como en la constancia, sin S.A. de C.V." />
        <Selector etiqueta="Régimen fiscal" value={f.regimen_fiscal} onChange={set('regimen_fiscal')} error={err.regimen_fiscal}>
          {regimenes.filter((r) => !tipo || r.tipo.includes(tipo)).filter((r) => r.clave !== '605' && r.clave !== '616').map((r) => <option key={r.clave} value={r.clave}>{r.clave} · {r.nombre}</option>)}
        </Selector>
        <div className="grid grid-cols-2 gap-3">
          <Campo etiqueta="C.P. de expedición" value={f.cp_expedicion} onChange={(e) => setF({ ...f, cp_expedicion: e.target.value.replace(/\D/g, '').slice(0, 5) })} error={err.cp_expedicion} inputMode="numeric" />
          <Selector etiqueta="Factura por" value={f.sucursal_id} onChange={set('sucursal_id')} error={err.sucursal_id}>
            <option value="">Todas las sucursales</option>
            {sucursales.map((s) => <option key={s.id} value={s.id}>{s.nombre}</option>)}
          </Selector>
        </div>
        <ErrorCaja error={error} />
      </div>
    </Modal>
  );
}

const leer = (archivo) => new Promise((ok, mal) => { const r = new FileReader(); r.onload = () => ok(String(r.result).split(',')[1] || ''); r.onerror = mal; r.readAsDataURL(archivo); });

function SubirCsd({ emisor, onCerrar, onListo }) {
  const [cer, setCer] = useState(null); const [key, setKey] = useState(null); const [pass, setPass] = useState('');
  const [err, setErr] = useState({}); const [error, setError] = useState(null); const [enviando, setEnviando] = useState(false);
  useEffect(() => { setCer(null); setKey(null); setPass(''); setErr({}); setError(null); }, [emisor]);
  if (!emisor) return null;
  async function subir() {
    setEnviando(true); setErr({}); setError(null);
    try { await api.post(`/facturacion/emisores/${emisor.id}/csd`, { cer: cer ? await leer(cer) : '', key: key ? await leer(key) : '', password: pass }); onListo(); }
    catch (ex) { if (ex.detalle?.campo) setErr({ [ex.detalle.campo]: ex.message }); else setError(ex); }
    setEnviando(false);
  }
  return (
    <Modal abierto onCerrar={onCerrar} titulo={`Sello digital de ${emisor.rfc}`} subtitulo="El CSD que da el SAT (no la e.firma). Se manda directo a Facturama: aquí no se guarda."
      pie={<><Boton variante="secundario" onClick={onCerrar}>Cancelar</Boton><Boton icono={Upload} cargando={enviando} onClick={subir} disabled={!cer || !key || !pass}>Subir a Facturama</Boton></>}>
      <div className="space-y-4">
        <label className="block"><span className="etiqueta">Certificado (.cer)</span>
          <input type="file" accept=".cer" onChange={(e) => setCer(e.target.files?.[0] || null)} className="block mt-1 text-[14px]" />
          {err.cer && <span className="text-[13px] text-danger">{err.cer}</span>}</label>
        <label className="block"><span className="etiqueta">Llave privada (.key)</span>
          <input type="file" accept=".key" onChange={(e) => setKey(e.target.files?.[0] || null)} className="block mt-1 text-[14px]" />
          {err.key && <span className="text-[13px] text-danger">{err.key}</span>}</label>
        <Campo etiqueta="Contraseña de la llave privada" {...SECRETO} name="csd-password" value={pass} onChange={(e) => setPass(e.target.value)} error={err.password} />
        <ErrorCaja error={error} />
      </div>
    </Modal>
  );
}
