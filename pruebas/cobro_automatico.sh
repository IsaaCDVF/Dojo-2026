#!/usr/bin/env bash
# Pruebas del cobro automático de mensualidades con tarjeta (Suscripciones de Mercado Pago) en MODO PRUEBA: no se cobra nada.
# Uso: ./pruebas/cobro_automatico.sh [http://localhost:8080]. Crea su propia familia; al final da de baja a los alumnos
# y deja Pagos en línea en el modo que tenías.
API=${1:-http://localhost:8080}
pasa=0; falla=0
prueba() { local cod; cod=$(curl -s -o /tmp/r.json -w '%{http_code}' -X "$3" "$API$4" -H 'Content-Type: application/json' ${5:+-H "Authorization: Bearer $5"} ${6:+-d "$6"} "${@:7}")
  if [ "$cod" = "$2" ]; then pasa=$((pasa+1)); echo "  ok   $1 ($cod)"; else falla=$((falla+1)); echo "  FALLA $1: esperaba $2, llegó $cod → $(head -c 300 /tmp/r.json)"; fi; }
campo() { php -r '$j=json_decode(file_get_contents("/tmp/r.json"),true); $e=$argv[1]; echo eval("return ".($e[0]==="[" ? "\$j$e" : $e).";");' -- "$1"; }
igual() { local v; v=$(campo "$2"); if [ "$v" = "$3" ]; then pasa=$((pasa+1)); echo "  ok   $1 ($v)"; else falla=$((falla+1)); echo "  FALLA $1: esperaba $3, llegó $v"; fi; }
L=BCDFGHJKLMNPQRSTVWXZ; c() { echo -n "${L:$((RANDOM%20)):1}"; }
curp() { echo "COAU$1HPL$(c)$(c)$(c)0$((RANDOM%10))"; }
FOTO='data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='
R=$RANDOM; TEL="22255$(printf '%05d' $R)"
HOY=$(date +%Y-%m-%d)
ALTA=$(date -d "-3 days" +%Y-%m-%d)
mens() { echo "count(array_filter(\$j['datos']['adeudos'], fn(\$l) => str_starts_with(\$l['clave'], 'mens:') && \$l['estado'] !== 'por_vencer'))"; }
yo()   { echo "count(array_filter(\$j['datos']['cobros'], fn(\$c) => \$c['id'] == $1))"; }

prueba "Login súper admin"                   200 POST /api/auth/login "" '{"email":"admin@dojoos.mx","password":"Dojo2026!"}'; ADM=$(campo "['datos']['token']")
prueba "Login Laura (admin de Norte)"        200 POST /api/auth/login "" '{"email":"laura@dojoos.mx","password":"Dojo2026!"}'; LAU=$(campo "['datos']['token']")
prueba "Roles de Laura"                      200 GET  /api/auth/yo "$LAU"
ADMN=$(campo "array_column(\$j['datos']['roles'], 'usuario_rol_id', 'rol')['admin_sucursal']")
prueba "Laura como admin de Norte"           200 POST /api/auth/rol "$LAU" "{\"usuario_rol_id\":$ADMN}"
prueba "Sucursales"                          200 GET  /api/sucursales "$ADM"
CENT=$(campo "array_column(\$j['datos'], 'id', 'clave')['CENT']")
prueba "Precio de la mensualidad en Centro"  201 POST /api/precios "$ADM" "{\"concepto_id\":1,\"monto\":\"650\",\"sucursal_id\":$CENT}"
prueba "Precio de la inscripción"            201 POST /api/precios "$ADM" '{"concepto_id":2,"monto":"500"}'
prueba "Pagos en línea: cómo está"           200 GET  /api/pasarela "$ADM"; MODO=$(campo "['datos']['modo']")
prueba "Modo prueba"                         200 PUT  /api/pasarela "$ADM" '{"modo":"prueba"}'

echo "Una mamá con dos hijos"
prueba "Alta de Mía con su mamá"             201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Mía\",\"apellido_paterno\":\"Auto$R\",\"fecha_nacimiento\":\"2014-02-11\",\"fecha_alta\":\"$ALTA\",\"curp\":\"$(curp 140211)\",\"foto\":\"$FOTO\",\"responsable\":{\"nombre\":\"Ana\",\"apellido_paterno\":\"Auto$R\",\"telefono\":\"$TEL\",\"parentesco\":\"madre\"}}"
MIA=$(campo "['datos']['id']"); RESP=$(campo "['datos']['responsable_id']")
prueba "Alta de Leo, hermano"                201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Leo\",\"apellido_paterno\":\"Auto$R\",\"fecha_nacimiento\":\"2016-03-03\",\"fecha_alta\":\"$ALTA\",\"curp\":\"$(curp 160303)\",\"foto\":\"$FOTO\",\"responsable\":{\"id\":$RESP,\"parentesco\":\"madre\"}}"
LEO=$(campo "['datos']['id']")
prueba "Acceso para la mamá"                 201 POST "/api/alumnos/$MIA/app" "$ADM" "{\"para\":\"responsable\",\"responsable_id\":$RESP}"
CR=$(campo "['datos']['codigo']")
prueba "Activa su cuenta"                    200 POST /api/app/activar "" "{\"usuario\":\"$TEL\",\"codigo\":\"$CR\",\"password\":\"Ana2026!x\"}"
ANA=$(campo "['datos']['token']")
prueba "Su cuenta debe la mensualidad"       200 GET  "/api/caja/estado-cuenta/$RESP" "$ADM"
igual  "Una por hijo"                        "$(mens)" "2"

echo "Activar el cobro automático"
prueba "Qué se le cobraría"                  200 GET  /api/app/cobro-automatico "$ANA"
igual  "Modo prueba"                         "['datos']['modo']" "prueba"
igual  "Las dos mensualidades"               "\$j['datos']['cuentas'][0]['monto'] . ' ' . count(\$j['datos']['cuentas'][0]['alumnos'])" "1300.00 2"
igual  "Aún no tiene"                        "\$j['datos']['cuentas'][0]['cobro'] === null ? 'no' : 'si'" "no"
igual  "Debe el mes: el primer cobro es hoy"  "['datos']['cuentas'][0]['primer_cobro']" "$HOY"
prueba "Correo mal escrito"                  422 POST /api/app/cobro-automatico "$ANA" '{"email":"ana"}'
prueba "Lo activa"                           201 POST /api/app/cobro-automatico "$ANA" "{\"email\":\"ana$R@correo.mx\"}"
C1=$(campo "['datos']['id']")
igual  "Falta autorizar la tarjeta"          "\$j['datos']['estado'] . ' ' . \$j['datos']['origen'] . ' ' . \$j['datos']['monto']" "pendiente prueba 1300.00"
prueba "Otra vez: ya tiene uno"              409 POST /api/app/cobro-automatico "$ANA" "{\"email\":\"ana$R@correo.mx\"}"
prueba "Sin autorizar no se cobra"           409 POST "/api/app/cobro-automatico/$C1/prueba" "$ANA" '{"accion":"aprobado"}'
prueba "Acción inventada"                    422 POST "/api/app/cobro-automatico/$C1/prueba" "$ANA" '{"accion":"regalo"}'
prueba "Autoriza su tarjeta (simulado)"      200 POST "/api/app/cobro-automatico/$C1/prueba" "$ANA" '{"accion":"autorizar"}'
igual  "Activo"                              "\$j['datos']['estado'] . ' ' . \$j['datos']['medio']" "activo visa"
prueba "Otro usuario no lo ve"               404 PUT  "/api/app/cobro-automatico/$C1" "$LAU" '{"estado":"pausado"}'

echo "Recepción lo ve"
prueba "Lista (súper admin)"                 200 GET  /api/cobros-automaticos "$ADM"
igual  "Ana aparece activa"                  "implode(',', array_map(fn(\$c) => \$c['estado'] . ':' . count(\$c['alumnos']), array_filter(\$j['datos']['cobros'], fn(\$c) => \$c['id'] == $C1)))" "activo:2"
prueba "Lista de Norte (Laura)"              200 GET  /api/cobros-automaticos "$LAU"
igual  "No ve a Ana (es de Centro)"          "$(yo $C1)" "0"
prueba "Ni lo puede pausar"                  403 PUT  "/api/cobros-automaticos/$C1" "$LAU" '{"estado":"pausado"}'
prueba "La caja sabe que tiene cobro automático" 200 GET "/api/caja/estado-cuenta/$RESP" "$ADM"
igual  "Activo en la cuenta"                 "\$j['datos']['cobro_automatico']['estado'] ?? 'nada'" "activo"

echo "Los cobros de cada mes"
prueba "Tarjeta sin fondos (simulado)"       200 POST "/api/app/cobro-automatico/$C1/prueba" "$ANA" '{"accion":"rechazado"}'
igual  "Queda en el historial, sigue activo" "\$j['datos']['estado'] . ' ' . \$j['datos']['historial'][0]['estado']" "activo rechazado"
prueba "Sigue debiendo"                      200 GET  "/api/caja/estado-cuenta/$RESP" "$ADM"
igual  "Las dos"                             "$(mens)" "2"
prueba "Cobro aprobado (simulado)"           200 POST "/api/app/cobro-automatico/$C1/prueba" "$ANA" '{"accion":"aprobado"}'
igual  "Con folio"                           "\$j['datos']['historial'][0]['estado'] . ' ' . (preg_match('/-R\\d{2}-\\d{6}\$/', (string) \$j['datos']['historial'][0]['folio']) ? 'folio' : 'sin')" "aprobado folio"
PAGO=$(campo "['datos']['historial'][0]['pago_id']")
igual  "El siguiente cobro, el próximo mes"  "\$j['datos']['proximo_cobro'] > '$HOY' ? 'si' : 'no'" "si"
prueba "Ya no debe la mensualidad"           200 GET  "/api/caja/estado-cuenta/$RESP" "$ADM"
igual  "Ninguna"                             "$(mens)" "0"
igual  "La inscripción sigue pendiente (se paga aparte)" "count(array_filter(\$j['datos']['adeudos'], fn(\$l) => str_starts_with(\$l['clave'], 'insc:')))" "2"
prueba "El recibo"                           200 GET  "/api/caja/pagos/$PAGO" "$ADM"
igual  "Dos mensualidades, 1300"             "count(\$j['datos']['lineas']) . ' ' . \$j['datos']['total']" "2 1300.00"
prueba "El corte lo cuenta"                  200 GET  /api/caja/corte "$ADM"
igual  "Aparece en el corte"                 "count(array_filter(\$j['datos']['pagos'], fn(\$p) => \$p['id'] == $PAGO))" "1"
prueba "La revisión de cada hora no cobra dos veces" 200 POST /api/avisos/revisar "$ADM"
prueba "Historial"                           200 GET  "/api/cobros-automaticos/$C1" "$ADM"
igual  "Un solo cobro aprobado"              "count(array_filter(\$j['datos']['historial'], fn(\$k) => \$k['estado'] === 'aprobado'))" "1"

echo "Si cambia el precio"
prueba "Mensualidad nueva en Centro: 700"    201 POST /api/precios "$ADM" "{\"concepto_id\":1,\"monto\":\"700\",\"sucursal_id\":$CENT}"
prueba "Revisión"                            200 POST /api/avisos/revisar "$ADM"
prueba "Monto al día"                        200 GET  "/api/cobros-automaticos/$C1" "$ADM"
igual  "1400"                                "['datos']['monto']" "1400.00"
prueba "Regresa a 650"                       201 POST /api/precios "$ADM" "{\"concepto_id\":1,\"monto\":\"650\",\"sucursal_id\":$CENT}"

echo "Pausar, reanudar y cancelar"
prueba "Lo pausa desde la app"               200 PUT  "/api/app/cobro-automatico/$C1" "$ANA" '{"estado":"pausado"}'
igual  "Pausado"                             "['datos']['estado']" "pausado"
prueba "Pausado no se cobra"                 409 POST "/api/app/cobro-automatico/$C1/prueba" "$ANA" '{"accion":"aprobado"}'
prueba "Estado inventado"                    422 PUT  "/api/app/cobro-automatico/$C1" "$ANA" '{"estado":"gratis"}'
prueba "Lo reanuda"                          200 PUT  "/api/app/cobro-automatico/$C1" "$ANA" '{"estado":"activo"}'
igual  "Activo"                              "['datos']['estado']" "activo"
prueba "Lo cancelan en recepción"            200 PUT  "/api/cobros-automaticos/$C1" "$ADM" '{"estado":"cancelado","motivo":"Lo pidió en mostrador"}'
igual  "Cancelado con motivo"                "\$j['datos']['estado'] . ': ' . \$j['datos']['motivo_cancelacion']" "cancelado: Lo pidió en mostrador"
prueba "Cancelado no se reanuda"             409 PUT  "/api/app/cobro-automatico/$C1" "$ANA" '{"estado":"activo"}'
prueba "En la app ya no lo tiene"            200 GET  /api/app/cobro-automatico "$ANA"
igual  "Sin cobro"                           "\$j['datos']['cuentas'][0]['cobro'] === null ? 'no' : 'si'" "no"

echo "Se dan de baja los hijos"
prueba "Lo vuelve a activar"                 201 POST /api/app/cobro-automatico "$ANA" "{\"email\":\"ana$R@correo.mx\"}"; C2=$(campo "['datos']['id']")
prueba "Autoriza"                            200 POST "/api/app/cobro-automatico/$C2/prueba" "$ANA" '{"accion":"autorizar"}'
for a in $MIA $LEO; do prueba "Baja del alumno $a" 200 PUT "/api/alumnos/$a/estado" "$ADM" '{"estado":"baja","motivo":"Prueba de cobro automático"}'; done
prueba "Revisión"                            200 POST /api/avisos/revisar "$ADM"
prueba "Cómo quedó"                          200 GET  "/api/cobros-automaticos/$C2" "$ADM"
igual  "Se canceló solo"                     "\$j['datos']['estado'] . ': ' . \$j['datos']['motivo_cancelacion']" "cancelado: Sin alumnos activos"
prueba "Sin alumnos no se activa"            422 POST /api/app/cobro-automatico "$ANA" "{\"email\":\"ana$R@correo.mx\"}"

echo "Con el cobro en línea apagado"
prueba "Apagado"                             200 PUT  /api/pasarela "$ADM" '{"modo":"apagado"}'
prueba "No se puede activar"                 409 POST /api/app/cobro-automatico "$ANA" "{\"email\":\"ana$R@correo.mx\"}"

echo "Dejar todo como estaba"
prueba "Regresa al modo que tenía ($MODO)"   200 PUT  /api/pasarela "$ADM" "{\"modo\":\"$MODO\"}"

echo; echo "Resultado: $pasa pasaron, $falla fallaron"; [ $falla -eq 0 ]
