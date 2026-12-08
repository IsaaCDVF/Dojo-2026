import { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { CalendarClock, CheckCircle2, CreditCard, ExternalLink, FlaskConical, Pause, Play, Receipt, ShieldCheck, XCircle } from 'lucide-react';
import { api, formato } from '../api';
import { Cabecera } from '../Marco';
import { Boton, Campo, Cargando, Chip, ErrorCaja, Hoja, Tarjeta, useDatos } from '../ui';

// Cobro automático: la mensualidad de cada hijo se cobra sola cada mes con su tarjeta (Suscripciones de Mercado Pago).
// La tarjeta se escribe en Mercado Pago, nunca en el sistema. En modo prueba hay botones para simular cada caso.

const ESTADO = {
  pendiente: ['oro', 'Falta autorizar tu tarjeta'],
  activo: ['ok', 'Activo'],
  pausado: ['info', 'En pausa'],
};
const MARCA = { visa: 'Visa', master: 'Mastercard', amex: 'American Express', debvisa: 'Visa débito', debmaster: 'Mastercard débito' };
const RESULTADO = { aprobado: ['ok', 'Cobrado'], rechazado: ['peligro', 'Rechazado'], pendiente: ['oro', 'En proceso'], sin_aplicar: ['oro', 'Revisar en recepción'] };

export default function CobroAutomatico() {
  const datos = useDatos(() => api.get('/app/cobro-automatico'), []);
  const d = datos.datos;
  const cuenta = d?.cuentas?.[0];
  const c = cuenta?.cobro;

  // Al volver de Mercado Pago: se pregunta si ya quedó autorizada (sin esperar el aviso)
  useEffect(() => {
    if (!c || c.estado !== 'pendiente' || c.origen !== 'mercadopago') return undefined;
    const t = setInterval(() => {
      if (document.visibilityState === 'visible') api.get(`/app/cobro-automatico/${c.id}/revisar`).then(datos.recargar).catch(() => {});
    }, 6000);
    return () => clearInterval(t);
  }, [c?.id, c?.estado]); // eslint-disable-line react-hooks/exhaustive-deps

  if (datos.cargando && !d) return <Cargando />;
  if (datos.error) return <><Cabecera titulo="Cobro automático" /><ErrorCaja error={datos.error} reintentar={datos.recargar} /></>;

  return (
    <>
      <Cabecera titulo="Cobro automático" />
      <div className="space-y-4">
        {d.modo === 'apagado' ? (
          <Tarjeta><p className="font-bold text-soft">El pago en línea no está activo en tu dojo. Pregunta en recepción.</p></Tarjeta>
        ) : !cuenta ? (
          <Tarjeta><p className="font-bold text-soft">No tienes alumnos activos a tu cargo.</p></Tarjeta>
        ) : c ? <Activo c={c} cuenta={cuenta} prueba={d.modo === 'prueba'} recargar={datos.recargar} />
          : <Activar cuenta={cuenta} email={d.email} prueba={d.modo === 'prueba'} recargar={datos.recargar} />}
        <Link to="/pagos" className="block"><Boton tono="contorno">Volver a mis pagos</Boton></Link>
      </div>
    </>
  );
}

function Resumen({ cuenta, monto }) {
  return (
    <ul className="mt-3 divide-y-2 divide-line">
      {cuenta.alumnos.map((a) => (
        <li key={a.nombre} className="flex justify-between py-2.5 font-bold"><span>Mensualidad · {a.nombre}</span><span className="tabular-nums">{formato.dinero(a.monto)}</span></li>
      ))}
      <li className="flex justify-between pt-3 text-[18px] font-black"><span>Cada mes</span><span className="tabular-nums">{formato.dinero(monto)}</span></li>
    </ul>
  );
}

function Activar({ cuenta, email, prueba, recargar }) {
  const [correo, setCorreo] = useState(email || '');
  const [enviando, setEnviando] = useState(false);
  const [error, setError] = useState(null);
  const hoy = cuenta.primer_cobro === new Date().toLocaleDateString('en-CA');

  async function activar() {
    setEnviando(true); setError(null);
    try {
      const c = await api.post('/app/cobro-automatico', { responsable_id: cuenta.responsable_id, email: correo.trim() });
      if (c.url_autorizar) { window.location.href = c.url_autorizar; return; }   // modo real: a Mercado Pago
      recargar();
    } catch (e) { setError(e); setEnviando(false); }
  }

  return (
    <>
      <section className="rounded-3xl p-6 bg-action/10 border-2 border-action/40 anim-entrar">
        <CalendarClock className="size-11 text-action" />
        <h2 className="text-[22px] font-black mt-2">Olvídate de pagar cada mes</h2>
        <p className="text-soft font-bold mt-1">La mensualidad se cobra sola con tu tarjeta el día {cuenta.dia_cobro} de cada mes y te llega el recibo aquí. Lo puedes pausar o cancelar cuando quieras.</p>
      </section>
      <Tarjeta>
        <h3 className="text-[19px] font-black">Lo que se cobraría</h3>
        <Resumen cuenta={cuenta} monto={cuenta.monto} />
        <p className="text-[14px] font-bold text-muted mt-3">Primer cobro: {hoy ? 'hoy (debes este mes)' : formato.fechaLarga(cuenta.primer_cobro)}. Los recargos o adeudos de otros meses se pagan aparte.</p>
      </Tarjeta>
      <Tarjeta>
        <Campo etiqueta="Correo de tu cuenta de Mercado Pago" type="email" inputMode="email" autoComplete="email" value={correo} onChange={(e) => setCorreo(e.target.value)}
          ayuda="Ahí autorizas tu tarjeta. Tu tarjeta nunca se guarda en el sistema del dojo." />
        <ErrorCaja error={error} />
        <Boton tono="oro" icono={CreditCard} className="mt-3" cargando={enviando} disabled={!correo.includes('@')} onClick={activar}>
          {prueba ? 'Activar (prueba)' : 'Activar con Mercado Pago'}
        </Boton>
        <p className="mt-3 flex items-center gap-2 text-[13px] font-semibold text-muted"><ShieldCheck className="size-4 shrink-0" />El cobro lo hace Mercado Pago. Si una vez no pasa tu tarjeta, lo reintenta en los días siguientes.</p>
      </Tarjeta>
    </>
  );
}

function Activo({ c, cuenta, prueba, recargar }) {
  const [haciendo, setHaciendo] = useState('');
  const [error, setError] = useState(null);
  const [confirmar, setConfirmar] = useState(false);
  const [tono, texto] = ESTADO[c.estado] || ['info', c.estado];

  async function hacer(clave, fn) {
    setHaciendo(clave); setError(null);
    try { await fn(); recargar(); setConfirmar(false); } catch (e) { setError(e); }
    setHaciendo('');
  }
  const estado = (e) => hacer(e, () => api.put(`/app/cobro-automatico/${c.id}`, { estado: e }));
  const simular = (a) => hacer(a, () => api.post(`/app/cobro-automatico/${c.id}/prueba`, { accion: a }));

  return (
    <>
      <Tarjeta>
        <div className="flex items-center justify-between gap-2"><h3 className="text-[19px] font-black">Tu cobro automático</h3><Chip tono={tono}>{texto}</Chip></div>
        <Resumen cuenta={cuenta} monto={c.monto} />
        <div className="mt-3 space-y-1 text-[14px] font-bold text-soft">
          {c.estado === 'activo' && c.proximo_cobro && <p className="flex items-center gap-2"><CalendarClock className="size-4" />Próximo cobro: {formato.fechaLarga(c.proximo_cobro)}</p>}
          {c.medio && <p className="flex items-center gap-2"><CreditCard className="size-4" />{MARCA[c.medio] || c.medio}{c.payer_email ? ` · ${c.payer_email}` : ''}</p>}
          {c.estado === 'pausado' && <p>No se cobrará hasta que lo reanudes.</p>}
        </div>
        {c.estado === 'pendiente' && (
          <div className="mt-4">
            <p className="font-bold text-soft">Termina de autorizar tu tarjeta en Mercado Pago para que empiece a cobrarse.</p>
            {c.url_autorizar && <a href={c.url_autorizar} className="block mt-3"><Boton tono="oro" icono={ExternalLink}>Ir a Mercado Pago</Boton></a>}
          </div>
        )}
        <ErrorCaja error={error} />
        <div className="grid grid-cols-2 gap-2 mt-4">
          {c.estado === 'activo' && <Boton tono="suave" icono={Pause} cargando={haciendo === 'pausado'} onClick={() => estado('pausado')} className="!min-h-12 !text-[13px]">Pausar</Boton>}
          {c.estado === 'pausado' && <Boton tono="accion" icono={Play} cargando={haciendo === 'activo'} onClick={() => estado('activo')} className="!min-h-12 !text-[13px]">Reanudar</Boton>}
          <Boton tono="suave" icono={XCircle} onClick={() => setConfirmar(true)} className={`!min-h-12 !text-[13px] ${c.estado === 'pendiente' ? 'col-span-2' : ''}`}>Cancelar</Boton>
        </div>
      </Tarjeta>

      {prueba && (
        <Tarjeta className="border-dashed !border-gold/60">
          <div className="flex items-center gap-2 font-black"><FlaskConical className="size-5 text-gold" />Modo prueba: no se cobra nada</div>
          <p className="text-[13px] text-muted font-semibold mt-1">Con Mercado Pago real, esto pasa solo cada mes. Aquí puedes ver cada caso.</p>
          <div className="grid grid-cols-2 gap-2 mt-3">
            {(c.estado === 'pendiente' ? [['autorizar', 'Autorizar tarjeta', 'accion']] : c.estado === 'activo' ? [['aprobado', 'Cobro aprobado', 'accion'], ['rechazado', 'Tarjeta rechazada', 'suave']] : [])
              .map(([k, t, tn]) => <Boton key={k} tono={tn} cargando={haciendo === k} onClick={() => simular(k)} className="!min-h-12 !text-[13px] !px-2">{t}</Boton>)}
          </div>
        </Tarjeta>
      )}

      {c.historial?.length > 0 && (
        <Tarjeta>
          <h3 className="text-[17px] font-black">Cobros</h3>
          <ul className="mt-2 divide-y-2 divide-line">
            {c.historial.map((k) => {
              const [t, x] = RESULTADO[k.estado] || ['info', k.estado];
              return (
                <li key={k.id} className="flex items-center gap-3 py-3">
                  <span className="grid place-items-center size-10 rounded-2xl bg-inset shrink-0">{k.estado === 'aprobado' ? <CheckCircle2 className="size-5 text-ok" /> : <Receipt className="size-5 text-muted" />}</span>
                  <div className="flex-1 min-w-0"><div className="font-black">{formato.fecha(k.fecha)}</div><div className="text-[13px] text-muted font-mono font-semibold truncate">{k.folio || (k.estado === 'rechazado' ? 'Mercado Pago lo reintenta' : '')}</div></div>
                  <div className="text-right"><div className="font-black tabular-nums">{formato.dinero(k.monto)}</div><Chip tono={t}>{x}</Chip></div>
                </li>
              );
            })}
          </ul>
        </Tarjeta>
      )}

      <Hoja abierta={confirmar} onCerrar={() => setConfirmar(false)} titulo="¿Cancelar el cobro automático?">
        <ErrorCaja error={error} />
        <p className="font-bold text-soft">Ya no se cobrará la mensualidad sola. Tendrás que pagar en la app o en recepción cada mes. Puedes volver a activarlo cuando quieras.</p>
        <div className="grid gap-2 mt-4">
          <Boton tono="peligro" cargando={haciendo === 'cancelado'} onClick={() => estado('cancelado')}>Sí, cancelar</Boton>
          <Boton tono="suave" onClick={() => setConfirmar(false)}>No, dejarlo</Boton>
        </div>
      </Hoja>
    </>
  );
}
