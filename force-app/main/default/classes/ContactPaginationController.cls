/**
 * @file        ContactPaginationController.cls
 * @description Controlador Apex (with sharing) para listar Contactos relacionados
 *              con una Cuenta usando paginación, ordenación y filtro por nombre.
 *              Diseñado para ser consumido por LWC mediante llamada imperativa.
 *
 *              Entrada:  accountId, pageSize, pageNumber, searchKey, sortBy, sortDirection
 *              Salida:   PageResult { contacts, totalRecords, totalPages }
 *
 * @author      @MarioECF
 */
public with sharing class ContactPaginationController {

    /**
     * Wrapper serializable para devolver al cliente los datos necesarios
     * para pintar la tabla y la paginación.
     */
    public class PageResult {
        @AuraEnabled public List<Contact> contacts;   // Contactos de la página actual
        @AuraEnabled public Integer totalRecords;     // Total de registros que cumplen el filtro
        @AuraEnabled public Integer totalPages;       // Número total de páginas (ceil)
        public PageResult(List<Contact> c, Integer tr, Integer tp){
            contacts = c; totalRecords = tr; totalPages = tp;
        }
    }

    /**
     * Devuelve la página solicitada de contactos de una Cuenta.
     *
     * Parámetros:
     *  - accountId:     Id de la Cuenta (obligatorio)
     *  - pageSize:      Tamaño de página (por defecto 15 si nulo/<=0)
     *  - pageNumber:    Número de página (por defecto 1 si nulo/<=0)
     *  - searchKey:     Filtro por nombre (LIKE %searchKey%)
     *  - sortBy:        Campo de ordenación (lista blanca: Name, Title, Email; por defecto Name)
     *  - sortDirection: 'ASC' o 'DESC' (por defecto ASC salvo que venga DESC)
     *
     * Notas:
     *  - Con with sharing: respeta reglas de compartición.
     *  - Usa LIMIT/OFFSET para paginar (adecuado para volúmenes moderados).
     *  - En datasets grandes, considerar keyset pagination.
     */
    @AuraEnabled
    public static PageResult getContactsPaginated(
        Id accountId,
        Integer pageSize,
        Integer pageNumber,
        String searchKey,
        String sortBy,
        String sortDirection
    ){
        // Validación de accountId
        if (accountId == null) {
            throw new AuraHandledException('accountId requerido');
        }

        // --------- Seguridad: permisos de objeto y FLS mínimos ----------
        if (!Schema.sObjectType.Contact.isAccessible()) {
            throw new AuraHandledException('No tienes permisos de lectura sobre Contact.');
        }
        // Comprobación FLS de los campos consultados
        if (!Schema.sObjectType.Contact.fields.Id.isAccessible()
         || !Schema.sObjectType.Contact.fields.Name.isAccessible()
         || !Schema.sObjectType.Contact.fields.Title.isAccessible()
         || !Schema.sObjectType.Contact.fields.Email.isAccessible()) {
            throw new AuraHandledException('No tienes permisos de lectura sobre todos los campos solicitados (Id, Name, Title, Email).');
        }

        // --------- Defaults y normalización de parámetros ----------
        Integer size = (pageSize == null || pageSize <= 0) ? 15 : pageSize;
        Integer page = (pageNumber == null || pageNumber <= 0) ? 1 : pageNumber;
        String dir = (String.isBlank(sortDirection) || sortDirection.toUpperCase() != 'DESC') ? 'ASC' : 'DESC';

        // Lista blanca para sortBy (evita SOQL injection y errores por campos no indexados/no seleccionados)
        Set<String> allowedSortFields = new Set<String>{ 'Name', 'Title', 'Email' };
        String orderField = String.isBlank(sortBy) ? 'Name' : sortBy.trim();
        if (!allowedSortFields.contains(orderField)) {
            orderField = 'Name';
        }

        // Filtro SOLO por nombre (LIKE %searchKey%)
        String likeKey = String.isBlank(searchKey) ? null : '%' + String.escapeSingleQuotes(searchKey) + '%';

        // WHERE dinámico
        String whereClause = ' WHERE AccountId = :accountId';
        if (likeKey != null) {
            whereClause += ' AND Name LIKE :likeKey';
        }

        // 1) Conteo total para construir paginación
        Integer total = Database.countQuery('SELECT COUNT() FROM Contact ' + whereClause);

        // 2) Cálculo de total de páginas (ceil) y ajuste de página solicitada
        Integer totalPages = (total == 0) ? 0 : (Integer) Math.ceil((Decimal) total / size);
        if (totalPages > 0 && page > totalPages) {
            page = totalPages;
        }

        // 3) Cálculo de OFFSET según la (posible) página ajustada
        Integer offsetRows = (page - 1) * size;

        // Control del límite de OFFSET (2.000 filas máximo). Para ir más allá, usar keyset pagination.
        if (offsetRows >= 2000) {
            // Alternativas: devolver página 1, o lanzar error claro
            throw new AuraHandledException('La página solicitada excede el límite de OFFSET (>= 2000). Usa paginación por keyset para navegar más allá.');
        }

        // 4) Consulta de la página actual (traer solo campos necesarios para la UI)
        List<Contact> rows;
        try {
            String orderByClause = ' ORDER BY ' + orderField + ' ' + dir;
            string soql= 'SELECT Id, Name, Title, Email FROM Contact ' + whereClause + orderByClause + ' LIMIT :size OFFSET :offsetRows';
             rows = Database.query(soql);
             System.debug(loggingLevel.FINE, 'ContactPagintionController.getContactsPaginated: ' + soql);

        } catch (Exception e) {
            // Registra detalles técnicos para admins/desarrolladores
            System.debug(LoggingLevel.ERROR, 'Error consultando contactos paginados: ' + e.getMessage() + ' | Stack: ' + e.getStackTraceString());
            // Devuelve mensaje seguro al cliente
            throw new AuraHandledException('Ha ocurrido un problema obteniendo los contactos. Inténtalo de nuevo más tarde.');
        }
       

        // Saneo FLS: elimina campos no accesibles (defensa adicional)
        rows = (List<Contact>) Security.stripInaccessible(AccessType.READABLE, rows).getRecords();

        // 5) Devolver wrapper
        return new PageResult(rows, total, totalPages);
    }
}

/*
 * Consideraciones adicionales implementadas:
 * - Validación sortBy con lista blanca: evita inyección SOQL en ORDER BY y errores por campos no permitidos.
 * - Comprobación de permisos de objeto y FLS previos a la consulta; y saneo posterior con Security.stripInaccessible.
 * - Ajuste de la página si se solicita una fuera de rango y control explícito del límite de OFFSET (>=2000 filas).
 * - Recomendación: para colecciones muy grandes, migrar a keyset pagination (WHERE con filtros por valores de la última fila + ORDER BY índices).
 */
