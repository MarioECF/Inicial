/**
 * CaseTriggerHandler
 * -----------------------------------------------------------------------------
 * Handler centralizado de la lógica del trigger de Case.
 *
 * Principios aplicados:
 * - Lógica de enriquecimiento del mismo registro (Case) en BEFORE (sin DML).
 * - Consultas en bulk (1 SOQL por lote), sin SOQL/DML dentro de bucles.
 * - Notificaciones (email) en AFTER, usando envío batched.
 * - 'with sharing' para respetar la seguridad de datos del usuario que ejecuta.
 *
 * Reglas de negocio implementadas:
 * 1) BEFORE INSERT
 *    - Validar que Prioridad__c no sea nulo (bloquea con addError).
 *    - Asignar Prioridad__c por Tipo_de_Caso__c.
 *    - Copiar Account.Name a Case.Description (si hay Account relacionada).
 *
 * 2) BEFORE UPDATE
 *    - Asignar Prioridad__c por Tipo_de_Caso__c.
 *    - Copiar Account.Name a Case.Description (si hay Account relacionada).
 *
 * 3) AFTER UPDATE
 *    - Intencionalmente sin lógica con el requisito vigente.
 *
 * 4) AFTER DELETE / AFTER UNDELETE
 *    - Enviar email al Owner notificando la acción realizada.
 */
public with sharing class CaseTriggerHandler {

    /**
     * BEFORE INSERT
     * -----------------------------------------------------------------------------
     * - Valida Prioridad__c (obligatorio al crear).
     * - Asigna Prioridad__c en base a Tipo_de_Caso__c.
     * - Copia Account.Name a Case.Description (si hay Account).
     *
     * @param casosNuevos Lista de casos en inserción (Trigger.new)
     */
    public void beforeInsert(List<Case> casosNuevos) {
        // Validación: Prioridad obligatoria
        for (Case casoNuevo : casosNuevos) {
            if (casoNuevo.Prioridad__c == null) {
                casoNuevo.addError('El campo Prioridad es obligatorio al crear el caso.');
            }
        }

        // Asignación de Prioridad por Tipo_de_Caso__c
        asignarPrioridadSegunTipo(casosNuevos);

        // Case.Description = Account.Name 
        poblarDescripcionConNombreDeCuenta(casosNuevos);
    }

    /**
     * BEFORE UPDATE
     * -----------------------------------------------------------------------------
     * - Asigna Prioridad__c en base a Tipo_de_Caso__c.
     * - Copia Account.Name a Case.Description (si hay Account).
     *
     * @param casosActualizados Lista de casos en actualización (Trigger.new)
     */
    public void beforeUpdate(List<Case> casosActualizados) {
        asignarPrioridadSegunTipo(casosActualizados);
        poblarDescripcionConNombreDeCuenta(casosActualizados);
    }

    /**
     * AFTER UPDATE
     * -----------------------------------------------------------------------------
     * Requisito vigente: no realizar acciones adicionales al actualizar.
     * Método presente por claridad y extensión futura.
     *
     * @param casosActualizados Lista de casos ya actualizados
     */
    public void afterUpdate(List<Case> casosActualizados) {
        // Intencionalmente sin implementación.
    }

    /**
     * AFTER DELETE
     * -----------------------------------------------------------------------------
     * Notifica al propietario (Owner) que el caso fue eliminado.
     *
     * @param casosEliminados Lista de casos eliminados (Trigger.old)
     */
    public void afterDelete(List<Case> casosEliminados) {
        enviarCorreoAlPropietario(casosEliminados, 'eliminado');
    }

    /**
     * AFTER UNDELETE
     * -----------------------------------------------------------------------------
     * Notifica al propietario (Owner) que el caso fue restaurado.
     *
     * @param casosRestaurados Lista de casos restaurados (Trigger.new)
     */
    public void afterUndelete(List<Case> casosRestaurados) {
        enviarCorreoAlPropietario(casosRestaurados, 'restaurado');
    }

    // ─────────────────────────────────────────────────────────────────────────────
    // Auxiliares privados (bulk-safe)
    // ─────────────────────────────────────────────────────────────────────────────

    /**
     * Asigna Prioridad__c según Tipo_de_Caso__c usando un mapa de correspondencia.
     * 
     *
     * @param casos Lote de casos a enriquecer
     */
    private void asignarPrioridadSegunTipo(List<Case> casos) {
        // Mapa tipo → prioridad 
        Map<String, String> tipoDeCasoAPrioridad = new Map<String, String>{
            'Incidencia' => 'Alta',
            'Consulta'   => 'Media',
            'Solicitud'  => 'Baja'
        };

        for (Case caso : casos) {
            String tipo = caso.Tipo_de_Caso__c;
            if (tipo != null && tipoDeCasoAPrioridad.containsKey(tipo)) {
                caso.Prioridad__c = tipoDeCasoAPrioridad.get(tipo);
            }
        }
    }

    /**
     * Copia Account.Name a Case.Description en BEFORE (sin DML).
     * - Recolecta AccountId de los cases con cuenta.
     * - Ejecuta 1 SOQL para traer Id/Name de esas Accounts.
     * - Asigna el Name en la Description del propio Case.
     *
     * @param casos Lote de casos 
     */
    private void poblarDescripcionConNombreDeCuenta(List<Case> casos) {
        // Recolectar Accounts involucradas
        Set<Id> cuentasIds = new Set<Id>();
        for (Case caso : casos) {
            if (caso.AccountId != null) {
                cuentasIds.add(caso.AccountId);
            }
        }
        if (cuentasIds.isEmpty()) return;

        // 1 SOQL bulk para nombres de Account
        Map<Id, Account> cuentasPorId = new Map<Id, Account>([
            SELECT Id, Name
            FROM Account
            WHERE Id IN :cuentasIds
        ]);

        // Asignación en el propio Case (BEFORE = sin DML)
        for (Case caso : casos) {
            if (caso.AccountId != null && cuentasPorId.containsKey(caso.AccountId)) {
                Account cuenta = cuentasPorId.get(caso.AccountId);
                caso.Description = String.valueOf(cuenta.Name);
            }
        }
    }

    /**
     * Envía un email sencillo al Owner de cada caso indicando la acción realizada.
     * - 1 SOQL para resolver emails de propietarios.
     * - Envío batched (Messaging.sendEmail(List)).
     *
     * @param casosParaNotificar Casos sobre los que notificar
     * @param etiquetaAccion     'eliminado' | 'restaurado'
     */
    private void enviarCorreoAlPropietario(List<Case> casosParaNotificar, String etiquetaAccion) {
        // Recolectar owners únicos
        Set<Id> propietariosIds = new Set<Id>();
        for (Case caso : casosParaNotificar) {
            propietariosIds.add(caso.OwnerId);
        }
        if (propietariosIds.isEmpty()) return;

        // 1 SOQL: emails de propietarios
        Map<Id, User> propietariosPorId = new Map<Id, User>([
            SELECT Id, Email
            FROM User
            WHERE Id IN :propietariosIds AND Email != null
        ]);

        // Construcción y envío en paquetes
        List<Messaging.SingleEmailMessage> mensajes = new List<Messaging.SingleEmailMessage>();
        for (Case caso : casosParaNotificar) {
            User propietario = propietariosPorId.get(caso.OwnerId);
            if (propietario == null || String.isBlank(propietario.Email)) continue;

            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new String[] { propietario.Email });
            mail.setSubject('Caso ' + etiquetaAccion + ': ' + caso.Description);
            mail.setPlainTextBody('El caso ' + caso.CaseNumber + ' ha sido ' + etiquetaAccion + '.');

            mensajes.add(mail);
        }

        if (!mensajes.isEmpty()) {
            Messaging.sendEmail(mensajes);
        }
    }
}
