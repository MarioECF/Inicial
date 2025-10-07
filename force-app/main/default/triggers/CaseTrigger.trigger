/**
 * CaseTrigger
 * -----------------------------------------------------------------------------
 * Trigger delgado sobre Case. Orquesta la ejecución por contexto y delega
 * absolutamente toda la lógica de negocio en CaseTriggerHandler.
 *
 * Contextos cubiertos:
 * - BEFORE INSERT : Validación de Prioridad + asignación por Tipo_de_Caso__c + Case.Description = Account.Name
 * - BEFORE UPDATE : Asignación por Tipo_de_Caso__c + Case.Description = Account.Name
 * - AFTER UPDATE  : (intencionalmente sin lógica con el requisito vigente)
 * - AFTER DELETE  : Envío de email al Owner notificando eliminación
 * - AFTER UNDELETE: Envío de email al Owner notificando restauración
 *
 * Buenas prácticas: patrón handler, trigger delgado, bulkificación en handler.
 */
trigger CaseTrigger on Case (
    before insert,
    before update,
    after update,
    after delete,
    after undelete
) {
    // Instancia única del handler para este contexto de ejecución
    CaseTriggerHandler handler = new CaseTriggerHandler();

    if (Trigger.isBefore) {
        if (Trigger.isInsert)  handler.beforeInsert(Trigger.new);
        if (Trigger.isUpdate)  handler.beforeUpdate(Trigger.new);
    }

    if (Trigger.isAfter) {
        if (Trigger.isUpdate)   handler.afterUpdate(Trigger.new);  
        if (Trigger.isDelete)   handler.afterDelete(Trigger.old);
        if (Trigger.isUndelete) handler.afterUndelete(Trigger.new);
    }
}
