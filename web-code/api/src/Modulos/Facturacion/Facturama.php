<?php
declare(strict_types=1);
namespace Dojo\Modulos\Facturacion;

use Dojo\Nucleo\ErrorApi;

/**
 * Cliente mínimo de Facturama, API Multiemisor (cada RFC sube su sello digital y factura desde la misma cuenta).
 * Sandbox: https://apisandbox.facturama.mx (cuenta gratis en dev.facturama.mx, sin validez fiscal).
 * Producción: https://api.facturama.mx. Autenticación: Basic con usuario y contraseña de la cuenta.
 * Docs: https://facturama.mx/docs/es/api-lite/pasos-api-multiemisor
 */
final class Facturama
{
    public function __construct(private readonly string $usuario, private readonly string $password, private readonly bool $sandbox) {}

    private function base(): string
    {
        return $this->sandbox ? 'https://apisandbox.facturama.mx' : 'https://api.facturama.mx';
    }

    /** POST /api-lite/4/cfdis → {Id, XmlBase64?, TaxStamp: {Uuid, Date}, ...} */
    public function emitir(array $cfdi): array
    {
        return $this->pedir('POST', '/api-lite/4/cfdis', $cfdi);
    }

    /** PDF, XML o HTML de un comprobante (Facturama lo regresa en base64) → contenido binario */
    public function documento(string $id, string $formato): string
    {
        $r = $this->pedir('GET', '/api/Cfdi/' . $formato . '/issuedLite/' . rawurlencode($id));
        $b = base64_decode(strtr((string) ($r['Content'] ?? ''), '-_', '+/'), true);
        if ($b === false || $b === '') throw new ErrorApi('Facturama no regresó el ' . strtoupper($formato), 502);
        return $b;
    }

    /** DELETE /api-lite/cfdis/{id}?motive=02 → {Status: canceled | pending | ...} */
    public function cancelar(string $id, string $motivo, ?string $uuidSustituto = null): array
    {
        return $this->pedir('DELETE', '/api-lite/cfdis/' . rawurlencode($id) . '?' . http_build_query(['motive' => $motivo] + ($uuidSustituto ? ['uuidReplacement' => $uuidSustituto] : [])));
    }

    /** Manda la factura por correo (Facturama la envía con su PDF y XML) */
    public function enviarCorreo(string $id, string $email): void
    {
        $this->pedir('POST', '/api/Cfdi?' . http_build_query(['cfdiType' => 'issuedLite', 'cfdiId' => $id, 'email' => $email]));
    }

    /** Sube el sello digital (CSD) de un RFC. La llave privada va directo al PAC: el sistema no la guarda. */
    public function subirCsd(string $rfc, string $cerBase64, string $keyBase64, string $password): array
    {
        $datos = ['Rfc' => strtoupper($rfc), 'Certificate' => $cerBase64, 'PrivateKey' => $keyBase64, 'PrivateKeyPassword' => $password];
        try {
            return $this->pedir('POST', '/api-lite/csds', $datos);
        } catch (ErrorApi $e) {
            // Si ya tenía uno, se reemplaza
            if (stripos($e->getMessage(), 'exist') === false && stripos($e->getMessage(), 'registrad') === false) throw $e;
            return $this->pedir('PUT', '/api-lite/csds/' . rawurlencode(strtoupper($rfc)), $datos);
        }
    }

    /** ¿Ese RFC ya tiene CSD en la cuenta? (también sirve para probar la conexión) */
    public function csd(string $rfc): ?array
    {
        try { return $this->pedir('GET', '/api-lite/csds/' . rawurlencode(strtoupper($rfc))); }
        catch (ErrorApi $e) { if ($e->estado === 404) return null; throw $e; }
    }

    /** Lista de CSD cargados: para "Probar conexión" */
    public function csds(): array
    {
        return $this->pedir('GET', '/api-lite/csds');
    }

    private function pedir(string $metodo, string $ruta, ?array $cuerpo = null): array
    {
        $ch = curl_init($this->base() . $ruta);
        $cab = ['Authorization: Basic ' . base64_encode($this->usuario . ':' . $this->password), 'Accept: application/json'];
        if ($cuerpo !== null) $cab[] = 'Content-Type: application/json';
        curl_setopt_array($ch, [CURLOPT_CUSTOMREQUEST => $metodo, CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 40, CURLOPT_CONNECTTIMEOUT => 8,
            CURLOPT_HTTPHEADER => $cab] + ($cuerpo !== null ? [CURLOPT_POSTFIELDS => json_encode($cuerpo, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES)] : []));
        $res = curl_exec($ch);
        $cod = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);
        if ($res === false) throw new ErrorApi('No se pudo conectar con Facturama' . ($err ? ": $err" : ''), 502);
        $j = json_decode((string) $res, true);
        if ($cod === 401 || $cod === 403) throw new ErrorApi('Facturama no aceptó el usuario o la contraseña: revísalos en Configuración → Facturación', 502);
        if ($cod === 404) throw new ErrorApi('Facturama: no encontrado', 404);
        if ($cod >= 400) throw new ErrorApi('Facturama: ' . self::mensaje($j, $cod), 502, ['pac' => $j]);
        return is_array($j) ? $j : [];
    }

    /** Facturama manda {Message, ModelState: {campo: [errores]}}: se junta en una frase legible */
    private static function mensaje(mixed $j, int $cod): string
    {
        if (!is_array($j)) return "HTTP $cod";
        $partes = [];
        foreach (($j['ModelState'] ?? []) as $errores) foreach ((array) $errores as $e) $partes[] = trim((string) $e);
        $m = $partes ? implode(' · ', array_unique($partes)) : (string) ($j['Message'] ?? $j['message'] ?? "HTTP $cod");
        return mb_substr($m, 0, 350);
    }
}
