/**
 * Controlador REST para gestionar registros Case.
 * Endpoints (urlMapping = '/cases/*'):
 *  - POST   /cases            -> createCase()  -> Crea un Case. 201 + {"id":"..."}
 *  - GET    /cases/{id}       -> getCase()     -> Recupera un Case. 200 + JSON del Case
 *  - PATCH  /cases/{id}       -> updateCase()  -> Actualiza parcialmente. 204 sin cuerpo
 *  - DELETE /cases/{id}       -> deleteCase()  -> Elimina un Case. 204 sin cuerpo
 *
 * Notas:
 *  - global with sharing: respeta las reglas de compartición del usuario.
 *  - La lógica de negocio y seguridad adicional vive en CaseService.
 *  - Las respuestas son JSON con Content-Type: application/json.
 */
@RestResource(urlMapping='/cases/*')
global with sharing class CaseRestController {

    @HttpPost
    global static void createCase() {
        try {
            // Deserializa el cuerpo de la petición (JSON) a un mapa genérico clave/valor.
            Map<String,Object> datos = (Map<String,Object>) JSON.deserializeUntyped(RestContext.request.requestBody.toString());
            // Delegación a la capa de servicio: crea el Case y devuelve su Id.
            Id casoId = CaseService.createCase(datos);
            // 201 Created con el identificador del recurso en el cuerpo (JSON).
            ok(201, '{"id":"' + casoId + '"}');
        } catch (CaseService.RestApiException e) {
            // Errores funcionales/validaciones mapeados a 400 Bad Request.
            error(400, e.getMessage());
        } catch (Exception e) {
            // Cualquier excepción no controlada -> 500 Internal Server Error.
            error(500, 'Internal Server Error');
        }
    }

    @HttpGet
    global static void getCase() {
        try {
            // Obtiene el Id desde la URL y recupera el registro vía servicio.
            Case caso = CaseService.getCase(obtenerIdDesdeUrl());
            // 200 OK con el SObject serializado a JSON (campos definidos por el servicio).
            ok(200, JSON.serialize(caso));
        } catch (CaseService.RestApiException e) {
            // Si no se encuentra o el servicio lanza error de contrato -> 404 Not Found.
            error(404, e.getMessage());
        } catch (Exception e) {
            // Error inesperado -> 500.
            error(500, 'Internal Server Error');
        }
    }

    @HttpPatch
    global static void updateCase() {
        try {
            // Deserializa campos a actualizar desde el cuerpo JSON.
            Map<String,Object> cambios = (Map<String,Object>) JSON.deserializeUntyped(RestContext.request.requestBody.toString());
            // Actualiza parcialmente el Case cuyo Id viene en la URL.
            CaseService.updateCase(obtenerIdDesdeUrl(), cambios);
            // 204 No Content: actualización exitosa sin contenido en la respuesta.
            ok(204, null);
        } catch (CaseService.RestApiException e) {
            // Errores de validación/negocio (p. ej., FLS, valores inválidos) -> 400.
            error(400, e.getMessage());
        } catch (Exception e) {
            // Error inesperado -> 500.
            error(500, 'Internal Server Error');
        }
    }

    @HttpDelete
    global static void deleteCase() {
        try {
            // Elimina el Case identificado por el último segmento de la URL.
            CaseService.deleteCase(obtenerIdDesdeUrl());
            // 204 No Content: borrado exitoso sin cuerpo.
            ok(204, null);
        } catch (CaseService.RestApiException e) {
            // Si no existe o no se puede borrar según la capa de servicio -> 404.
            error(404, e.getMessage());
        } catch (Exception e) {
            // Error inesperado -> 500.
            error(500, 'Internal Server Error');
        }
    }

    /**
     * Extrae el Id (Salesforce) del último segmento de la URI de la petición.
     * Ejemplo: /services/apexrest/cases/500XXXXXXXXXXXX -> "500XXXXXXXXXXXX"
     * Nota: si la URI termina en '/', el substring podría quedar vacío y el cast a Id fallará.
     */
    private static Id obtenerIdDesdeUrl() {
        String uri = RestContext.request.requestURI;          // URI completa de la solicitud.
        String idComoTexto = uri.substring(uri.lastIndexOf('/') + 1); // Segmento tras el último '/'.
        return (Id) idComoTexto;                              // Conversión a tipo Id (lanza excepción si no es válido).
    }

    /**
     * Helper para respuestas exitosas en JSON.
     * @param codigo Código HTTP (200, 201, 204, etc.).
     * @param cuerpo Cadena JSON o null si no hay cuerpo (p. ej., 204).
     */
    private static void ok(Integer codigo, String cuerpo) {
        RestContext.response.statusCode = codigo;
        RestContext.response.addHeader('Content-Type','application/json');
        if (cuerpo != null) RestContext.response.responseBody = Blob.valueOf(cuerpo);
    }

    /**
     * Helper para respuestas de error uniformes en JSON.
     * @param codigo Código HTTP (400, 404, 500, etc.).
     * @param mensaje Mensaje a incluir en el campo "error" del JSON de respuesta.
     * Nota: se escapan comillas simples para no romper el JSON construido manualmente.
     */
    private static void error(Integer codigo, String mensaje) {
        RestContext.response.statusCode = codigo;
        RestContext.response.addHeader('Content-Type','application/json');
        RestContext.response.responseBody =
            Blob.valueOf('{"error":"' + String.escapeSingleQuotes(mensaje) + '"}');
    }
}
