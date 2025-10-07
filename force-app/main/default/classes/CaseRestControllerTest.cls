/**
 * Suite de pruebas para el controlador REST CaseRestController.
 * - Cubre el flujo completo CRUD vía REST: POST, GET, PATCH y DELETE.
 * - Simula llamadas HTTP construyendo RestRequest/RestResponse en RestContext.
 * - Valida los códigos de estado y parsea respuestas JSON cuando es necesario.
 */
@isTest
private class CaseRestControllerTest {

    /**
     * Devuelve un valor válido del picklist Prioridad__c.
     * Estrategia:
     *  - Describe del campo (FLS + tipo).
     *  - Si es Picklist y hay valores, usa el primero.
     *  - Ante cualquier excepción o ausencia de valores, retorna 'Media' como fallback.
     * Nota: evita que el test dependa de la configuración exacta del picklist en cada org.
     */
    private static String obtenerCualquierPrioridad() {
        try {
            Schema.DescribeFieldResult df = Case.Prioridad__c.getDescribe();
            if (df.isAccessible() && df.getType() == Schema.DisplayType.Picklist) {
                List<Schema.PicklistEntry> valores = df.getPicklistValues();
                if (!valores.isEmpty()) return valores[0].getValue(); // primer valor disponible
            }
        } catch (Exception e) {} // silencia cualquier diferencia de configuración y cae al fallback
        return 'Media'; // valor por defecto seguro para el test
    }

    /**
     * Prueba de extremo a extremo del controlador:
     * 1) POST /cases  -> crea un Case y devuelve 201 con {"id": "..."}.
     * 2) GET /cases/{id} -> recupera el Case y devuelve 200.
     * 3) PATCH /cases/{id} -> actualiza parcialmente y devuelve 204 sin cuerpo.
     * 4) DELETE /cases/{id} -> elimina y devuelve 204 sin cuerpo.
     *
     * Se valida el statusCode tras cada operación y se reutiliza el Id retornado por el POST.
     */
    @isTest static void pruebaFlujoCRUD() {
        // Obtiene una prioridad válida para minimizar dependencias de configuración
        String prioridad = obtenerCualquierPrioridad();

        Test.startTest();

        // =========================
        // POST /services/apexrest/cases
        // =========================
        RestContext.request = new RestRequest();
        RestContext.response = new RestResponse();
        RestContext.request.requestURI = '/services/apexrest/cases';           // Ruta del recurso
        RestContext.request.httpMethod = 'POST';                                // Verbo HTTP
        RestContext.request.addHeader('Content-Type','application/json');       // Cuerpo JSON
        RestContext.request.requestBody = Blob.valueOf(
            '{"Subject":"Test","Origin":"Web","Status":"New","Prioridad__c":"' + prioridad + '"}'
        ); // Payload mínimo requerido por el servicio
        CaseRestController.createCase();                                        // Ejecuta el endpoint
        System.assertEquals(201, RestContext.response.statusCode);              // Valida 201 Created

        // Extrae el Id del Case creado desde la respuesta JSON del POST
        String casoId = (String)((Map<String,Object>)JSON.deserializeUntyped(
            RestContext.response.responseBody.toString()
        )).get('id');

        // =========================
        // GET /services/apexrest/cases/{id}
        // =========================
        RestContext.request = new RestRequest();
        RestContext.response = new RestResponse();
        RestContext.request.requestURI = '/services/apexrest/cases/' + casoId;  // Recurso específico
        RestContext.request.httpMethod = 'GET';
        CaseRestController.getCase();                                           // Ejecuta el endpoint
        System.assertEquals(200, RestContext.response.statusCode);              // Valida 200 OK

        // =========================
        // PATCH /services/apexrest/cases/{id}
        // =========================
        // Intenta usar un segundo valor de picklist distinto (si existe) para probar actualización
        String nuevaPrioridad = prioridad;
        try {
            List<Schema.PicklistEntry> vals = Case.Prioridad__c.getDescribe().getPicklistValues();
            if (vals.size() > 1) nuevaPrioridad = vals[1].getValue();           // Escoge un valor alternativo
        } catch (Exception e) {} // si falla, se mantiene la prioridad original

        RestContext.request = new RestRequest();
        RestContext.response = new RestResponse();
        RestContext.request.requestURI = '/services/apexrest/cases/' + casoId;
        RestContext.request.httpMethod = 'PATCH';
        RestContext.request.addHeader('Content-Type','application/json');
        RestContext.request.requestBody = Blob.valueOf(
            '{"Status":"Closed","Prioridad__c":"' + nuevaPrioridad + '"}'
        ); // Cuerpo con cambios parciales
        CaseRestController.updateCase();                                        // Ejecuta el endpoint
        System.assertEquals(204, RestContext.response.statusCode);              // Valida 204 No Content

        // =========================
        // DELETE /services/apexrest/cases/{id}
        // =========================
        RestContext.request = new RestRequest();
        RestContext.response = new RestResponse();
        RestContext.request.requestURI = '/services/apexrest/cases/' + casoId;
        RestContext.request.httpMethod = 'DELETE';
        CaseRestController.deleteCase();                                        // Ejecuta el endpoint
        System.assertEquals(204, RestContext.response.statusCode);              // Valida 204 No Content

        Test.stopTest();
    }
}
