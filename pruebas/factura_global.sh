#!/usr/bin/env bash
# Pruebas de la factura global (público en general) en MODO PRUEBA: no se habla con Facturama ni con el SAT.
# En modo prueba se permite hacer la global del mes en curso (en sandbox y real, solo meses que ya terminaron).
# Uso: ./pruebas/factura_global.sh [http://localhost:8080]. Crea su propia familia y deja la facturación como estaba.
API=${1:-http://localhost:8080}
pasa=0; falla=0
prueba() { local cod; cod=$(curl -s -o /tmp/r.json -w '%{http_code}' -X "$3" "$API$4" -H 'Content-Type: application/json' ${5:+-H "Authorization: Bearer $5"} ${6:+-d "$6"} "${@:7}")
  if [ "$cod" = "$2" ]; then pasa=$((pasa+1)); echo "  ok   $1 ($cod)"; else falla=$((falla+1)); echo "  FALLA $1: esperaba $2, llegó $cod → $(head -c 300 /tmp/r.json)"; fi; }
campo() { php -r '$j=json_decode(file_get_contents("/tmp/r.json"),true); $e=$argv[1]; echo eval("return ".($e[0]==="[" ? "\$j$e" : $e).";");' -- "$1"; }
igual() { local v; v=$(campo "$2"); if [ "$v" = "$3" ]; then pasa=$((pasa+1)); echo "  ok   $1 ($v)"; else falla=$((falla+1)); echo "  FALLA $1: esperaba $3, llegó $v"; fi; }
L=BCDFGHJKLMNPQRSTVWXZ; c() { echo -n "${L:$((RANDOM%20)):1}"; }
curp() { echo "GALB$1HPL$(c)$(c)$(c)0$((RANDOM%10))"; }
FOTO='data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='
R=$RANDOM; TEL="22266$(printf '%05d' $R)"
MES=$(date +%Y-%m); SIG=$(date -d "$(date +%Y-%m-01) +1 month" +%Y-%m); ANT=$(date -d "$(date +%Y-%m-01) -1 month" +%Y-%m)
DATOS='"rfc":"XIQB891116QE4","razon_social":"Berenice Ximo Quezada","regimen_fiscal":"612","cp_fiscal":"72000","uso_cfdi":"G03"'
yo() { echo "implode('', array_map(fn(\$e) => json_encode(\$e), array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['emisor_id'] == $GENERAL)))"; }

prueba "Login súper admin"                   200 POST /api/auth/login "" '{"email":"admin@dojoos.mx","password":"Dojo2026!"}'; ADM=$(campo "['datos']['token']")
prueba "Login Laura (admin de Norte)"        200 POST /api/auth/login "" '{"email":"laura@dojoos.mx","password":"Dojo2026!"}'; LAU=$(campo "['datos']['token']")
prueba "Roles de Laura"                      200 GET  /api/auth/yo "$LAU"
ADMN=$(campo "array_column(\$j['datos']['roles'], 'usuario_rol_id', 'rol')['admin_sucursal']")
prueba "Laura como admin de Norte"           200 POST /api/auth/rol "$LAU" "{\"usuario_rol_id\":$ADMN}"
prueba "Sucursales"                          200 GET  /api/sucursales "$ADM"
CENT=$(campo "array_column(\$j['datos'], 'id', 'clave')['CENT']")
prueba "Mensualidad en Centro"               201 POST /api/precios "$ADM" "{\"concepto_id\":1,\"monto\":\"650\",\"sucursal_id\":$CENT}"
prueba "Inscripción en Centro"               201 POST /api/precios "$ADM" "{\"concepto_id\":2,\"monto\":\"500\",\"sucursal_id\":$CENT}"

echo "Configuración"
prueba "Cómo está"                           200 GET  /api/facturacion "$ADM"
MODO=$(campo "['datos']['modo']"); AUTO=$(campo "\$j['datos']['global_automatica'] ? 'true' : 'false'")
GENERAL=$(campo "implode('', array_map(fn(\$e) => \$e['id'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['activo'] && \$e['sucursal_id'] === null)))")
NUEVO=""
if [ -z "$GENERAL" ]; then
  INACTIVO=$(campo "implode('', array_slice(array_map(fn(\$e) => \$e['id'], array_filter(\$j['datos']['emisores'], fn(\$e) => !\$e['activo'] && \$e['sucursal_id'] === null && \$e['rfc'] === 'EKU9003173C9')), 0, 1))")
  if [ -n "$INACTIVO" ]; then
    prueba "Reactiva el RFC de pruebas"      200 PUT  "/api/facturacion/emisores/$INACTIVO" "$ADM" '{"activo":true}'; GENERAL=$INACTIVO
  else
    prueba "RFC que factura (pruebas del SAT)" 201 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU9003173C9","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"601","cp_expedicion":"42501"}'
    GENERAL=$(campo "implode('', array_map(fn(\$e) => \$e['id'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['activo'] && \$e['sucursal_id'] === null)))")
  fi
  NUEVO=$GENERAL
else
  pasa=$((pasa+1)); echo "  ok   Ya hay un RFC para todas las sucursales (se usa ese)"
fi
prueba "Modo prueba, global a mano"          200 PUT  /api/facturacion "$ADM" '{"modo":"prueba","global_automatica":false,"permitir_app":true,"plazo_dias":30}'
igual  "Guardado"                            "\$j['datos']['global_automatica'] ? 'sola' : 'a mano'" "a mano"
CP=$(campo "implode('', array_map(fn(\$e) => \$e['cp_expedicion'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['id'] == $GENERAL)))")

echo "Pagos del mes"
prueba "Alta de Leo con su mamá"             201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Leo\",\"apellido_paterno\":\"Global$R\",\"fecha_nacimiento\":\"2013-05-02\",\"curp\":\"$(curp 130502)\",\"foto\":\"$FOTO\",\"responsable\":{\"nombre\":\"Rosa\",\"apellido_paterno\":\"Global$R\",\"telefono\":\"$TEL\",\"parentesco\":\"madre\"}}"
LEO=$(campo "['datos']['id']"); RESP=$(campo "['datos']['responsable_id']")
prueba "Alta de Ema, hermana"                201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Ema\",\"apellido_paterno\":\"Global$R\",\"fecha_nacimiento\":\"2015-07-07\",\"curp\":\"$(curp 150707)\",\"foto\":\"$FOTO\",\"responsable\":{\"id\":$RESP,\"parentesco\":\"madre\"}}"
EMA=$(campo "['datos']['id']")
prueba "Inscripción de Leo en efectivo"      201 POST /api/caja/cobros "$ADM" "{\"responsable_id\":$RESP,\"metodo\":\"efectivo\",\"claves\":[\"insc:$LEO\"]}"
P1=$(campo "['datos']['id']"); F1=$(campo "['datos']['folio']")
prueba "Inscripción de Ema por transferencia" 201 POST /api/caja/cobros "$ADM" "{\"responsable_id\":$RESP,\"metodo\":\"transferencia\",\"referencia\":\"GL$R\",\"claves\":[\"insc:$EMA\"]}"
P2=$(campo "['datos']['id']")
prueba "Lo de Ema sí lo facturan a su nombre" 201 POST /api/facturas "$ADM" "{\"pago_id\":$P2,$DATOS}"

echo "Qué iría en la global"
prueba "Global de este mes"                  200 GET  "/api/facturas/global?periodo=$MES" "$ADM"
igual  "En prueba se puede antes de que cierre el mes" "\$j['datos']['emisores'] ? (json_decode($(yo), true)['se_puede'] ? 'si' : json_decode($(yo), true)['motivo']) : 'sin RFC'" "si"
igual  "Lleva el pago de Leo"                "in_array($P1, array_column(json_decode($(yo), true)['recibos'], 'pago_id')) ? 'si' : 'no'" "si"
igual  "No el de Ema (ya facturado)"         "in_array($P2, array_column(json_decode($(yo), true)['recibos'], 'pago_id')) ? 'si' : 'no'" "no"
igual  "Subtotal + IVA = total"              "(\$x = json_decode($(yo), true)) ? number_format(\$x['subtotal'] + \$x['iva'], 2, '.', '') === \$x['total'] ? 'cuadra' : 'no cuadra' : ''" "cuadra"
TOTAL=$(campo "json_decode($(yo), true)['total']"); N=$(campo "json_decode($(yo), true)['pagos']")
prueba "Mes pasado (ya cerró)"               200 GET  "/api/facturas/global?periodo=$ANT" "$ADM"
igual  "Responde aunque no haya pagos"       "['datos']['periodo']" "$ANT"
prueba "Mes mal escrito"                     422 GET  "/api/facturas/global?periodo=2026-13" "$ADM"
prueba "Laura no ve la del RFC general"      200 GET  "/api/facturas/global?periodo=$MES" "$LAU"
igual  "Lista vacía para Norte (no tiene RFC propio)" "count(array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['emisor_id'] == $GENERAL))" "0"

echo "Hacerla"
prueba "Mes que no llega"                    409 POST /api/facturas/global "$ADM" "{\"periodo\":\"$SIG\",\"emisor_id\":$GENERAL}"
prueba "Mes mal escrito"                     422 POST /api/facturas/global "$ADM" "{\"periodo\":\"2026/12\",\"emisor_id\":$GENERAL}"
prueba "RFC que no existe"                   404 POST /api/facturas/global "$ADM" "{\"periodo\":\"$MES\",\"emisor_id\":999999}"
prueba "Laura no la hace (abarca todas las sucursales)" 403 POST /api/facturas/global "$LAU" "{\"periodo\":\"$MES\",\"emisor_id\":$GENERAL}"
prueba "Factura global"                      201 POST /api/facturas/global "$ADM" "{\"periodo\":\"$MES\",\"emisor_id\":$GENERAL}"
G1=$(campo "['datos']['id']"); FOLG=$(campo "['datos']['folio']")
igual  "Al público en general"               "\$j['datos']['tipo'] . ' ' . \$j['datos']['rfc_receptor'] . ' ' . \$j['datos']['nombre_receptor'] . ' ' . \$j['datos']['regimen_receptor'] . ' ' . \$j['datos']['uso_cfdi']" "global XAXX010101000 PUBLICO EN GENERAL 616 S01"
igual  "C.P. del propio dojo"                "['datos']['cp_receptor']" "$CP"
igual  "Del mes, con todos sus pagos"        "\$j['datos']['periodo'] . ' ' . \$j['datos']['pagos'] . ' ' . \$j['datos']['total']" "$MES $N $TOTAL"
igual  "Timbrada en prueba"                  "\$j['datos']['estado'] . ' ' . \$j['datos']['origen']" "timbrada prueba"
prueba "Otra vez: ya está"                   409 POST /api/facturas/global "$ADM" "{\"periodo\":\"$MES\",\"emisor_id\":$GENERAL}"
prueba "XML"                                 200 GET  "/api/facturas/$G1/xml" "$ADM"
igual  "Con InformacionGlobal del mes"       "str_contains(base64_decode(\$j['datos']['base64']), 'Periodicidad=\"04\" Meses=\"$(date +%m)\" Año=\"$(date +%Y)\"') ? 'si' : 'no'" "si"
igual  "Cada recibo es un concepto Venta"    "(\$x = base64_decode(\$j['datos']['base64'])) && str_contains(\$x, 'NoIdentificacion=\"$F1\"') && str_contains(\$x, 'ClaveUnidad=\"ACT\" Descripcion=\"Venta\"') ? 'si' : 'no'" "si"
igual  "Y tantos conceptos como pagos"       "substr_count(base64_decode(\$j['datos']['base64']), '<cfdi:Concepto ')" "$N"
prueba "La hoja"                             200 GET  "/api/facturas/$G1/pdf" "$ADM"
igual  "Dice que es global"                  "str_contains(base64_decode(\$j['datos']['base64']), 'Factura global') ? 'si' : 'no'" "si"
prueba "Laura no la descarga"                403 GET  "/api/facturas/$G1/pdf" "$LAU"
prueba "Ya está hecha"                       200 GET  "/api/facturas/global?periodo=$MES" "$ADM"
igual  "Con su folio y sus pagos"            "(\$x = json_decode($(yo), true)) ? \$x['factura']['folio'] . ' ' . \$x['factura']['pagos'] : ''" "$FOLG $N"
prueba "En la lista de facturas"             200 GET  "/api/facturas?q=$F1" "$ADM"
igual  "Se encuentra por el recibo que incluye" "implode('', array_map(fn(\$f) => \$f['tipo'] . ':' . \$f['pagos'], array_filter(\$j['datos']['facturas'], fn(\$f) => \$f['id'] == $G1)))" "global:$N"

echo "Lo que ya va en la global"
prueba "El recibo de Leo"                    200 GET  "/api/facturas/pago/$P1" "$ADM"
igual  "Ya no se factura aparte"             "(\$j['datos']['facturable'] ? 'si' : 'no') . ' ' . (str_contains(\$j['datos']['motivo'], 'factura global') ? 'global' : \$j['datos']['motivo'])" "no global"
prueba "Facturarlo a nombre de alguien: no"  409 POST /api/facturas "$ADM" "{\"pago_id\":$P1,$DATOS}"
prueba "Cancelar el pago en caja: no"        409 PUT  "/api/caja/pagos/$P1/cancelar" "$ADM" '{"motivo":"Prueba"}'
prueba "Pago nuevo del mismo mes"            201 POST /api/caja/cobros "$ADM" "{\"responsable_id\":$RESP,\"metodo\":\"efectivo\",\"claves\":$(curl -s "$API/api/caja/estado-cuenta/$RESP" -H "Authorization: Bearer $ADM" | php -r '$j=json_decode(stream_get_contents(STDIN),true); echo json_encode(array_values(array_slice(array_map(fn($l)=>$l["clave"], array_filter($j["datos"]["adeudos"], fn($l)=>str_starts_with($l["clave"],"mens:") && $l["estado"]!=="por_vencer")),0,1)));')}"
P3=$(campo "['datos']['id']")
prueba "La global ya hecha no se toca"       200 GET  "/api/facturas/global?periodo=$MES" "$ADM"
igual  "Sigue con los mismos pagos"          "json_decode($(yo), true)['factura']['pagos']" "$N"

echo "Cancelarla"
prueba "Laura no la cancela"                 403 POST "/api/facturas/$G1/cancelar" "$LAU" '{"motivo":"02"}'
prueba "Cancela la global"                   200 POST "/api/facturas/$G1/cancelar" "$ADM" '{"motivo":"02"}'
prueba "El recibo de Leo se libera"          200 GET  "/api/facturas/pago/$P1" "$ADM"
igual  "Se puede facturar otra vez"          "\$j['datos']['facturable'] ? 'si' : \$j['datos']['motivo']" "si"
prueba "Se rehace con los pagos nuevos"      201 POST /api/facturas/global "$ADM" "{\"periodo\":\"$MES\",\"emisor_id\":$GENERAL}"
G2=$(campo "['datos']['id']")
igual  "Folio siguiente y un pago más (o el mismo si no hubo adeudo)" "(\$j['datos']['folio'] > $FOLG ? 'siguiente' : 'mismo') . ' ' . (\$j['datos']['pagos'] >= $N ? 'completa' : 'faltan')" "siguiente completa"

echo "Que se haga sola"
prueba "Activa la global automática"         200 PUT  /api/facturacion "$ADM" '{"global_automatica":true}'
igual  "Activada"                            "\$j['datos']['global_automatica'] ? 'sola' : 'a mano'" "sola"

echo "Dejar todo como estaba"
prueba "Cancela la global de la prueba"      200 POST "/api/facturas/$G2/cancelar" "$ADM" '{"motivo":"03"}'
prueba "Regresa la configuración ($MODO)"    200 PUT  /api/facturacion "$ADM" "{\"modo\":\"$MODO\",\"global_automatica\":$AUTO}"
if [ -n "$NUEVO" ] && [ "$MODO" = "apagado" ]; then prueba "Desactiva el RFC de prueba" 200 PUT "/api/facturacion/emisores/$NUEVO" "$ADM" '{"activo":false}'; fi
for a in $LEO $EMA; do prueba "Baja del alumno $a" 200 PUT "/api/alumnos/$a/estado" "$ADM" '{"estado":"baja","motivo":"Prueba de factura global"}'; done

echo; echo "Resultado: $pasa pasaron, $falla fallaron"; [ $falla -eq 0 ]
