/**
 * Servicio de dominio para gestionar registros Case a través de operaciones CRUD.
 * - Expone métodos llamados por el controlador REST.
 * - Aplica validaciones funcionales y de seguridad (CRUD/FLS mediante stripInaccessible).
 * - Convierte errores DML en RestApiException para un manejo homogéneo en la capa REST.
 */
public with sharing class CaseService {

    /** Excepción de contrato para comunicar errores de validación/permiso/DML a la capa REST. */
    public class RestApiException extends Exception {}

    // =========================================================================
    // CREATE
    // =========================================================================
    /**
     * Crea un Case a partir de un mapa de datos deserializado desde JSON.
     * Requiere: Subject, Origin, Status y Prioridad__c.
     * Valida permisos de creación (CRUD) y FLS (stripInaccessible en modo CREATABLE).
     * @param datos Mapa con los campos a establecer.
     * @return Id del Case insertado.
     * @throws RestApiException si faltan campos, faltan permisos o falla el DML.
     */
    public static Id createCase(Map<String,Object> datos) {
        // 1) Extraer y validar presencia de campos obligatorios del payload
        String asunto         = (String) datos.get('Subject');
        String origen         = (String) datos.get('Origin');
        String estado         = (String) datos.get('Status');
        Object valorPrioridad = datos.get('Prioridad__c');

        if (String.isBlank(asunto) || String.isBlank(origen) || String.isBlank(estado))
            throw new RestApiException('Missing required fields');
        if (valorPrioridad == null || String.valueOf(valorPrioridad).trim() == '')
            throw new RestApiException('Missing Prioridad__c');

        // 2) Comprobar CRUD a nivel de objeto (create)
        if (!Case.SObjectType.getDescribe().isCreateable())
            throw new RestApiException('No create permission');

        // 3) Construir el registro Case con los valores recibidos
        Case caso = new Case(Subject = asunto, Origin = origen, Status = estado);
        // Asignación dinámica del campo custom (permite tipos compatibles con el esquema)
        caso.put('Prioridad__c', valorPrioridad);

        // 4) Aplicar FLS: elimina del registro los campos no creables en el contexto del usuario
        SObjectAccessDecision decCreate =
            Security.stripInaccessible(AccessType.CREATABLE, new List<SObject>{ caso });
        if (!decCreate.getRemovedFields().isEmpty())
            // Si se removieron campos por FLS, lo tratamos como error funcional
            throw new RestApiException('FLS blocked fields on create');

        // 5) DML con captura de errores y traducción a excepción de contrato
        try { insert caso; }
        catch (DmlException e) { throw new RestApiException(e.getDmlMessage(0)); }

        return caso.Id;
    }

    // =========================================================================
    // READ
    // =========================================================================
    /**
     * Recupera un Case por Id, devolviendo solo los campos necesarios.
     * Valida permiso de lectura (CRUD) y aplica FLS (READABLE).
     * @param casoId Id del Case a recuperar.
     * @return Case con campos visibles según FLS.
     * @throws RestApiException si no hay permiso de lectura o no se encuentra.
     */
    public static Case getCase(Id casoId) {
        // 1) Comprobar permiso de lectura sobre el objeto
        if (!Case.SObjectType.getDescribe().isAccessible())
            throw new RestApiException('No read permission');

        // 2) Consulta de campos acotados para minimizar exposición y costos
        List<Case> filas = [
            SELECT Id, Subject, Origin, Status, Prioridad__c
            FROM Case
            WHERE Id = :casoId
            LIMIT 1
        ];
        if (filas.isEmpty()) throw new RestApiException('Not found');

        // 3) Aplicar FLS de lectura para ocultar campos no accesibles
        SObjectAccessDecision decRead =
            Security.stripInaccessible(AccessType.READABLE, filas);
        return (Case) decRead.getRecords()[0];
    }

    // =========================================================================
    // UPDATE
    // =========================================================================
    /**
     * Actualiza parcialmente un Case usando solo los campos presentes en el mapa.
     * Valida permiso de actualización (CRUD) y FLS (UPDATABLE).
     * @param casoId Id del Case a actualizar.
     * @param cambios Mapa con los campos a modificar (Subject, Origin, Status, Prioridad__c).
     * @throws RestApiException si Id es nulo, faltan permisos o falla el DML.
     */
    public static void updateCase(Id casoId, Map<String,Object> cambios) {
        // 1) Validaciones básicas e isUpdateable()
        if (casoId == null) throw new RestApiException('Invalid Id');
        if (!Case.SObjectType.getDescribe().isUpdateable())
            throw new RestApiException('No update permission');

        // 2) “Stub” con Id: solo los campos asignados se envían a DML (parche parcial)
        Case caso = new Case(Id = casoId);
        if (cambios.containsKey('Subject'))      caso.Subject = (String) cambios.get('Subject');
        if (cambios.containsKey('Origin'))       caso.Origin  = (String) cambios.get('Origin');
        if (cambios.containsKey('Status'))       caso.Status  = (String) cambios.get('Status');
        if (cambios.containsKey('Prioridad__c')) caso.put('Prioridad__c', cambios.get('Prioridad__c'));

        // 3) Aplicar FLS de actualización: remueve campos no editables por el usuario
        SObjectAccessDecision decUpdate =
            Security.stripInaccessible(AccessType.UPDATABLE, new List<SObject>{ caso });
        if (!decUpdate.getRemovedFields().isEmpty())
            throw new RestApiException('FLS blocked fields on update');

        // 4) DML con manejo de error
        try { update caso; }
        catch (DmlException e) { throw new RestApiException(e.getDmlMessage(0)); }
    }

    // =========================================================================
    // DELETE
    // =========================================================================
    /**
     * Elimina un Case por Id, validando permiso de borrado (CRUD).
     * @param casoId Id del Case a eliminar.
     * @throws RestApiException si el Id es nulo, no hay permisos o falla el DML.
     */
    public static void deleteCase(Id casoId) {
        // 1) Validaciones básicas e isDeletable()
        if (casoId == null) throw new RestApiException('Invalid Id');
        if (!Case.SObjectType.getDescribe().isDeletable())
            throw new RestApiException('No delete permission');

        // 2) DML con captura de error
        try { delete new Case(Id = casoId); }
        catch (DmlException e) { throw new RestApiException(e.getDmlMessage(0)); }
    }
}
