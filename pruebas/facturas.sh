#!/usr/bin/env bash
# Pruebas de la facturación electrónica (CFDI 4.0) en MODO PRUEBA: no se habla con Facturama ni con el SAT.
# Uso: ./pruebas/facturas.sh [http://localhost:8080]. Crea su propia familia. Si no hay RFC que facture, da de alta uno
# de prueba y al final lo desactiva; deja la facturación en el modo que tenías.
API=${1:-http://localhost:8080}
pasa=0; falla=0
prueba() { local cod; cod=$(curl -s -o /tmp/r.json -w '%{http_code}' -X "$3" "$API$4" -H 'Content-Type: application/json' ${5:+-H "Authorization: Bearer $5"} ${6:+-d "$6"} "${@:7}")
  if [ "$cod" = "$2" ]; then pasa=$((pasa+1)); echo "  ok   $1 ($cod)"; else falla=$((falla+1)); echo "  FALLA $1: esperaba $2, llegó $cod → $(head -c 300 /tmp/r.json)"; fi; }
campo() { php -r '$j=json_decode(file_get_contents("/tmp/r.json"),true); $e=$argv[1]; echo eval("return ".($e[0]==="[" ? "\$j$e" : $e).";");' -- "$1"; }
igual() { local v; v=$(campo "$2"); if [ "$v" = "$3" ]; then pasa=$((pasa+1)); echo "  ok   $1 ($v)"; else falla=$((falla+1)); echo "  FALLA $1: esperaba $3, llegó $v"; fi; }
L=BCDFGHJKLMNPQRSTVWXZ; c() { echo -n "${L:$((RANDOM%20)):1}"; }
curp() { echo "FAUR$1HPL$(c)$(c)$(c)0$((RANDOM%10))"; }
FOTO='data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='
R=$RANDOM; TEL="22277$(printf '%05d' $R)"
DATOS='"rfc":"XIQB891116QE4","razon_social":"Berenice Ximo Quezada","regimen_fiscal":"612","cp_fiscal":"72000","uso_cfdi":"G03"'

prueba "Login súper admin"                   200 POST /api/auth/login "" '{"email":"admin@dojoos.mx","password":"Dojo2026!"}'; ADM=$(campo "['datos']['token']")
prueba "Login Laura (admin de Norte)"        200 POST /api/auth/login "" '{"email":"laura@dojoos.mx","password":"Dojo2026!"}'; LAU=$(campo "['datos']['token']")
prueba "Roles de Laura"                      200 GET  /api/auth/yo "$LAU"
ADMN=$(campo "array_column(\$j['datos']['roles'], 'usuario_rol_id', 'rol')['admin_sucursal']")
prueba "Laura como admin de Norte"           200 POST /api/auth/rol "$LAU" "{\"usuario_rol_id\":$ADMN}"
prueba "Laura no configura la facturación"   403 GET  /api/facturacion "$LAU"
prueba "Sucursales"                          200 GET  /api/sucursales "$ADM"
CENT=$(campo "array_column(\$j['datos'], 'id', 'clave')['CENT']")
prueba "Mensualidad en Centro"               201 POST /api/precios "$ADM" "{\"concepto_id\":1,\"monto\":\"650\",\"sucursal_id\":$CENT}"
prueba "Inscripción en Centro"               201 POST /api/precios "$ADM" "{\"concepto_id\":2,\"monto\":\"500\",\"sucursal_id\":$CENT}"

echo "Configuración"
prueba "Cómo está"                           200 GET  /api/facturacion "$ADM"
MODO=$(campo "['datos']['modo']"); USUARIO=$(campo "(string) \$j['datos']['usuario']")
GENERAL=$(campo "implode('', array_map(fn(\$e) => \$e['id'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['activo'] && \$e['sucursal_id'] === null)))")
igual  "Trae los regímenes del SAT"          "count(\$j['datos']['regimenes']) > 15 ? 'si' : 'no'" "si"
prueba "RFC mal escrito"                     422 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU90031","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"601","cp_expedicion":"42501"}'
prueba "Régimen de asalariado no factura"    422 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU9003173C9","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"605","cp_expedicion":"42501"}'
prueba "Régimen de persona con RFC de empresa" 422 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU9003173C9","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"612","cp_expedicion":"42501"}'
prueba "Código postal incompleto"            422 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU9003173C9","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"601","cp_expedicion":"425"}'
NUEVO=""; REACTIVADO=""
if [ -z "$GENERAL" ]; then
  curl -s -o /tmp/r.json "$API/api/facturacion" -H "Authorization: Bearer $ADM"   # los RFC que ya existían (también inactivos)
  INACTIVO=$(campo "implode('', array_slice(array_map(fn(\$e) => \$e['id'], array_filter(\$j['datos']['emisores'], fn(\$e) => !\$e['activo'] && \$e['sucursal_id'] === null && \$e['rfc'] === 'EKU9003173C9')), 0, 1))")
  if [ -n "$INACTIVO" ]; then
    prueba "Reactiva el RFC de pruebas de otra corrida" 200 PUT "/api/facturacion/emisores/$INACTIVO" "$ADM" '{"activo":true}'
    igual "Razón social en mayúsculas"       "implode('', array_map(fn(\$e) => \$e['razon_social'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['id'] == $INACTIVO)))" "ESCUELA KEMPER URGATE"
    GENERAL=$INACTIVO; REACTIVADO=$INACTIVO
  else
    prueba "RFC que factura (el de pruebas del SAT)" 201 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU9003173C9","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"601","cp_expedicion":"42501"}'
    GENERAL=$(campo "implode('', array_map(fn(\$e) => \$e['id'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['activo'] && \$e['sucursal_id'] === null)))"); NUEVO=$GENERAL
    igual "Razón social en mayúsculas"       "implode('', array_map(fn(\$e) => \$e['razon_social'], array_filter(\$j['datos']['emisores'], fn(\$e) => \$e['id'] == $GENERAL)))" "ESCUELA KEMPER URGATE"
  fi
else
  echo "  (ya hay un RFC para todas las sucursales: se usa ese)"
fi
prueba "Otro para todas: no"                 409 POST /api/facturacion/emisores "$ADM" '{"rfc":"EKU9003173C9","razon_social":"Escuela Kemper Urgate","regimen_fiscal":"601","cp_expedicion":"42501"}'
prueba "Clave del SAT mal escrita"           422 PUT  /api/facturacion "$ADM" '{"conceptos":[{"id":1,"clave_sat":"123"}]}'
prueba "Serie con números"                   422 PUT  /api/facturacion "$ADM" '{"serie":"F1"}'
if [ -z "$USUARIO" ]; then prueba "Sandbox sin cuenta de Facturama" 422 PUT /api/facturacion "$ADM" '{"modo":"sandbox"}'; fi
prueba "Modo prueba, IVA incluido"           200 PUT  /api/facturacion "$ADM" '{"modo":"prueba","iva":"incluido","permitir_app":true,"plazo_dias":30}'
SERIE=$(campo "['datos']['serie']")
prueba "En prueba no se sube sello digital"  409 POST "/api/facturacion/emisores/$GENERAL/csd" "$ADM" '{"cer":"QQ==","key":"QQ==","password":"x"}'
prueba "En prueba no se prueba Facturama"    409 POST /api/facturacion/probar "$ADM"

echo "Una familia paga en caja"
prueba "Alta de Sofía con su papá"           201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Sofía\",\"apellido_paterno\":\"Factura$R\",\"fecha_nacimiento\":\"2013-05-02\",\"curp\":\"$(curp 130502)\",\"foto\":\"$FOTO\",\"responsable\":{\"nombre\":\"Bruno\",\"apellido_paterno\":\"Factura$R\",\"telefono\":\"$TEL\",\"parentesco\":\"padre\"}}"
SOF=$(campo "['datos']['id']"); RESP=$(campo "['datos']['responsable_id']")
prueba "Alta de Iker, hermano"               201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Iker\",\"apellido_paterno\":\"Factura$R\",\"fecha_nacimiento\":\"2015-07-07\",\"curp\":\"$(curp 150707)\",\"foto\":\"$FOTO\",\"responsable\":{\"id\":$RESP,\"parentesco\":\"padre\"}}"
IKER=$(campo "['datos']['id']")
prueba "Lo que debe"                         200 GET  "/api/caja/estado-cuenta/$RESP" "$ADM"
CS=$(campo "json_encode(array_values(array_map(fn(\$l) => \$l['clave'], array_filter(\$j['datos']['adeudos'], fn(\$l) => \$l['alumno_id'] == $SOF && (str_starts_with(\$l['clave'], 'insc:') || \$l['estado'] !== 'por_vencer')))))")
prueba "Paga lo de Sofía en efectivo"        201 POST /api/caja/cobros "$ADM" "{\"responsable_id\":$RESP,\"metodo\":\"efectivo\",\"claves\":$CS}"
PAGO=$(campo "['datos']['id']"); TOTAL=$(campo "['datos']['total']")
prueba "Paga la inscripción de Iker por transferencia" 201 POST /api/caja/cobros "$ADM" "{\"responsable_id\":$RESP,\"metodo\":\"transferencia\",\"referencia\":\"FAC$R\",\"claves\":[\"insc:$IKER\"]}"
PAGO2=$(campo "['datos']['id']")
prueba "Otra familia: Ana con su mamá"       201 POST /api/alumnos "$ADM" "{\"sucursal_id\":$CENT,\"nombre\":\"Ana\",\"apellido_paterno\":\"Otra$R\",\"fecha_nacimiento\":\"2014-01-09\",\"curp\":\"$(curp 140109)\",\"foto\":\"$FOTO\",\"responsable\":{\"nombre\":\"Eva\",\"apellido_paterno\":\"Otra$R\",\"telefono\":\"22288$(printf '%05d' $R)\",\"parentesco\":\"madre\"}}"
ANA=$(campo "['datos']['id']"); RESP3=$(campo "['datos']['responsable_id']")
prueba "Paga su inscripción"                 201 POST /api/caja/cobros "$ADM" "{\"responsable_id\":$RESP3,\"metodo\":\"efectivo\",\"claves\":[\"insc:$ANA\"]}"
PAGO3=$(campo "['datos']['id']")

echo "Facturar en caja"
prueba "Qué se facturaría"                   200 GET  "/api/facturas/pago/$PAGO" "$ADM"
igual  "Se puede"                            "\$j['datos']['facturable'] ? 'si' : \$j['datos']['motivo']" "si"
igual  "Mismo total que el recibo"           "['datos']['vista']['total']" "$TOTAL"
igual  "Subtotal + IVA = total"              "number_format(\$j['datos']['vista']['subtotal'] + \$j['datos']['vista']['iva'], 2, '.', '')" "$TOTAL"
igual  "IVA desglosado"                      "round(\$j['datos']['vista']['iva'] / \$j['datos']['vista']['subtotal'], 2)" "0.16"
igual  "Cada concepto dice de qué alumno"    "count(array_filter(\$j['datos']['vista']['conceptos'], fn(\$c) => str_contains(\$c, 'Sofía'))) == count(\$j['datos']['vista']['conceptos']) ? 'si' : 'no'" "si"
igual  "Aún sin datos fiscales"              "\$j['datos']['perfil'] === null ? 'nada' : 'hay'" "nada"
prueba "RFC mal escrito"                     422 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,\"rfc\":\"XIQB8911\",\"razon_social\":\"Berenice\",\"regimen_fiscal\":\"612\",\"cp_fiscal\":\"72000\",\"uso_cfdi\":\"G03\"}"
prueba "Régimen de empresa con RFC de persona" 422 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,\"rfc\":\"XIQB891116QE4\",\"razon_social\":\"Berenice\",\"regimen_fiscal\":\"601\",\"cp_fiscal\":\"72000\",\"uso_cfdi\":\"G03\"}"
prueba "Sin obligaciones: uso G03 no"        422 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,\"rfc\":\"XIQB891116QE4\",\"razon_social\":\"Berenice\",\"regimen_fiscal\":\"616\",\"cp_fiscal\":\"72000\",\"uso_cfdi\":\"G03\"}"
prueba "Empresa con S.A. de C.V."            422 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,\"rfc\":\"URE180429TM6\",\"razon_social\":\"Universidad Robotica Española SA de CV\",\"regimen_fiscal\":\"601\",\"cp_fiscal\":\"86991\",\"uso_cfdi\":\"G03\"}"
prueba "Público en general no"               422 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,\"rfc\":\"XAXX010101000\",\"razon_social\":\"Publico en general\",\"regimen_fiscal\":\"616\",\"cp_fiscal\":\"72000\",\"uso_cfdi\":\"S01\"}"
prueba "Laura no factura pagos de Centro"    403 POST /api/facturas "$LAU" "{\"pago_id\":$PAGO,$DATOS}"
prueba "Factura"                             201 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,$DATOS,\"email\":\"bruno$R@correo.mx\"}"
F1=$(campo "['datos']['id']"); FOLIO1=$(campo "['datos']['folio']"); UUID1=$(campo "['datos']['uuid_sat']")
igual  "Timbrada en modo prueba"             "\$j['datos']['estado'] . ' ' . \$j['datos']['origen'] . ' ' . \$j['datos']['serie']" "timbrada prueba $SERIE"
igual  "Con folio fiscal (UUID)"             "preg_match('/^[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[0-9A-F]{4}-[0-9A-F]{12}\$/', \$j['datos']['uuid_sat']) ? 'si' : 'no'" "si"
igual  "Datos del cliente en mayúsculas"     "\$j['datos']['rfc_receptor'] . ' ' . \$j['datos']['nombre_receptor']" "XIQB891116QE4 BERENICE XIMO QUEZADA"
igual  "Efectivo = forma de pago 01, total" "\$j['datos']['forma_pago'] . ' ' . \$j['datos']['total']" "01 $TOTAL"
igual  "No regresa el XML en la lista"       "array_key_exists('xml', \$j['datos']) ? 'si' : 'no'" "no"
prueba "Dos veces: no"                       409 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,$DATOS}"
prueba "El recibo ya dice que tiene factura" 200 GET  "/api/facturas/pago/$PAGO" "$ADM"
igual  "Factura y ya no facturable"          "\$j['datos']['factura']['id'] . ' ' . (\$j['datos']['facturable'] ? 'si' : 'no')" "$F1 no"
igual  "Se guardaron sus datos fiscales"     "\$j['datos']['perfil']['rfc'] . ' ' . \$j['datos']['perfil']['email']" "XIQB891116QE4 bruno$R@correo.mx"
prueba "XML"                                 200 GET  "/api/facturas/$F1/xml" "$ADM"
igual  "Es un CFDI 4.0 con su UUID"          "(\$x = base64_decode(\$j['datos']['base64'])) && str_contains(\$x, 'Version=\"4.0\"') && str_contains(\$x, '$UUID1') && str_contains(\$x, 'Rfc=\"XIQB891116QE4\"') ? 'si' : 'no'" "si"
igual  "Con su IVA"                          "str_contains(base64_decode(\$j['datos']['base64']), 'TotalImpuestosTrasladados') ? 'si' : 'no'" "si"
igual  "Que se descarga como .xml"           "str_ends_with(\$j['datos']['nombre'], '.xml') . ' ' . \$j['datos']['tipo']" "1 application/xml"
prueba "Representación impresa"             200 GET  "/api/facturas/$F1/pdf" "$ADM"
igual  "En prueba dice que no tiene validez" "\$j['datos']['tipo'] . ' ' . (str_contains(base64_decode(\$j['datos']['base64']), 'SIN VALIDEZ FISCAL') ? 'aviso' : 'sin aviso')" "text/html aviso"
prueba "Formato inventado"                   422 GET  "/api/facturas/$F1/doc" "$ADM"
prueba "Laura no la descarga"                403 GET  "/api/facturas/$F1/pdf" "$LAU"
prueba "Lista de facturas"                   200 GET  /api/facturas "$ADM"
igual  "Aparece con su recibo"               "implode('', array_map(fn(\$f) => \$f['recibo'] ? 'si' : 'no', array_filter(\$j['datos']['facturas'], fn(\$f) => \$f['id'] == $F1)))" "si"
prueba "Buscar por RFC"                      200 GET  "/api/facturas?q=XIQB891116" "$ADM"
igual  "La encuentra"                        "count(array_filter(\$j['datos']['facturas'], fn(\$f) => \$f['id'] == $F1))" "1"
prueba "Lista de Norte (Laura)"              200 GET  /api/facturas "$LAU"
igual  "No la ve"                            "count(array_filter(\$j['datos']['facturas'], fn(\$f) => \$f['id'] == $F1))" "0"

echo "Cancelar"
prueba "No se cancela un pago con factura"   409 PUT  "/api/caja/pagos/$PAGO/cancelar" "$ADM" '{"motivo":"Prueba"}'
prueba "Motivo inventado"                    422 POST "/api/facturas/$F1/cancelar" "$ADM" '{"motivo":"99"}'
prueba "Laura no cancela facturas de Centro" 403 POST "/api/facturas/$F1/cancelar" "$LAU" '{"motivo":"02"}'
prueba "Cancela: tenía errores"              200 POST "/api/facturas/$F1/cancelar" "$ADM" '{"motivo":"02"}'
igual  "Cancelada"                           "\$j['datos']['estado'] . ': ' . \$j['datos']['motivo_texto']" "cancelada: Tiene errores (sin relación)"
prueba "Dos veces: no"                       409 POST "/api/facturas/$F1/cancelar" "$ADM" '{"motivo":"02"}'
prueba "Se vuelve a facturar con datos bien" 201 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,$DATOS}"
F2=$(campo "['datos']['id']")
igual  "Folio siguiente, otro UUID"          "(\$j['datos']['folio'] == $FOLIO1 + 1 ? 'siguiente' : 'otro') . ' ' . (\$j['datos']['uuid_sat'] !== '$UUID1' ? 'nuevo' : 'igual')" "siguiente nuevo"
prueba "Lista: canceladas aparte"            200 GET  "/api/facturas?estado=canceladas&q=XIQB891116" "$ADM"
igual  "Está la primera y no la nueva"        "(in_array($F1, array_column(\$j['datos']['facturas'], 'id')) ? 'si' : 'no') . (in_array($F2, array_column(\$j['datos']['facturas'], 'id')) ? ' y la nueva' : '')" "si"

echo "Desde la app"
prueba "Acceso para el papá"                 201 POST "/api/alumnos/$SOF/app" "$ADM" "{\"para\":\"responsable\",\"responsable_id\":$RESP}"
CR=$(campo "['datos']['codigo']")
prueba "Activa su cuenta"                    200 POST /api/app/activar "" "{\"usuario\":\"$TEL\",\"codigo\":\"$CR\",\"password\":\"Bruno2026!x\"}"
PAPA=$(campo "['datos']['token']")
prueba "Sus pagos y facturas"                200 GET  /api/app/facturas "$PAPA"
igual  "Ve sus datos fiscales"               "['datos']['perfil']['rfc']" "XIQB891116QE4"
igual  "El pago de Sofía ya facturado"       "implode('', array_map(fn(\$p) => \$p['factura']['id'] ?? 'sin', array_filter(\$j['datos']['pagos'], fn(\$p) => \$p['pago_id'] == $PAGO)))" "$F2"
igual  "El de Iker se puede facturar"        "implode('', array_map(fn(\$p) => \$p['facturable'] ? 'si' : \$p['motivo'], array_filter(\$j['datos']['pagos'], fn(\$p) => \$p['pago_id'] == $PAGO2)))" "si"
prueba "Datos fiscales: uso que no va"       422 PUT  /api/app/datos-fiscales "$PAPA" '{"rfc":"XIQB891116QE4","razon_social":"Berenice Ximo Quezada","regimen_fiscal":"605","cp_fiscal":"72000","uso_cfdi":"G03"}'
prueba "Datos fiscales: sin efectos fiscales" 200 PUT  /api/app/datos-fiscales "$PAPA" '{"rfc":"XIQB891116QE4","razon_social":"Berenice Ximo Quezada","regimen_fiscal":"605","cp_fiscal":"72000","uso_cfdi":"S01"}'
prueba "No pide facturas de otra familia"    404 POST /api/app/facturas "$PAPA" "{\"pago_id\":$PAGO3,$DATOS}"
prueba "Pide la de Iker"                     201 POST /api/app/facturas "$PAPA" "{\"pago_id\":$PAGO2,$DATOS}"
F3=$(campo "['datos']['id']")
igual  "Desde la app, por transferencia (03)" "\$j['datos']['solicitada_en'] . ' ' . \$j['datos']['forma_pago']" "app 03"
prueba "La descarga"                         200 GET  "/api/app/facturas/$F3/xml" "$PAPA"
prueba "Otro no la descarga"                 404 GET  "/api/app/facturas/$F3/xml" "$LAU"

echo "Si el dojo factura solo en recepción"
prueba "Sin facturas desde la app"           200 PUT  /api/facturacion "$ADM" '{"permitir_app":false}'
prueba "Cancela la de Iker"                  200 POST "/api/facturas/$F3/cancelar" "$ADM" '{"motivo":"03"}'
prueba "La app ya no deja pedirla"           409 POST /api/app/facturas "$PAPA" "{\"pago_id\":$PAGO2,$DATOS}"
prueba "Recepción sí"                        201 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO2,$DATOS}"
prueba "Regresa la opción"                   200 PUT  /api/facturacion "$ADM" '{"permitir_app":true}'

echo "Con la facturación apagada"
prueba "Apagada"                             200 PUT  /api/facturacion "$ADM" '{"modo":"apagado"}'
prueba "Qué se facturaría"                   200 GET  "/api/facturas/pago/$PAGO2" "$ADM"
igual  "Apagada"                             "['datos']['modo']" "apagado"
prueba "Facturar: no"                        409 POST /api/facturas "$ADM" "{\"pago_id\":$PAGO,$DATOS}"

echo "Dejar todo como estaba"
prueba "Regresa al modo que tenía ($MODO)"   200 PUT  /api/facturacion "$ADM" "{\"modo\":\"$MODO\"}"
Q="$NUEVO$REACTIVADO"; if [ -n "$Q" ] && [ "$MODO" = "apagado" ]; then prueba "Desactiva el RFC de prueba" 200 PUT "/api/facturacion/emisores/$Q" "$ADM" '{"activo":false}'; fi
for a in $SOF $IKER $ANA; do prueba "Baja del alumno $a" 200 PUT "/api/alumnos/$a/estado" "$ADM" '{"estado":"baja","motivo":"Prueba de facturas"}'; done

echo; echo "Resultado: $pasa pasaron, $falla fallaron"; [ $falla -eq 0 ]
