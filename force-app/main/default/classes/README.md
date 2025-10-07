README – Uso en Workbench 
Clases:

CaseService

CaseRestController

CaseRestControllerTest 
----------------------------------------------------------------------------------------
Requisitos:

Usuario con API Enabled.

Permisos CRUD/FLS sobre Case.

Campo Prioridad__c (picklist) con algún valor (ej. Media).

----------------------------------------------------------------------------------------
Endpoint:

Base: /services/apexrest/cases

Pasos en Workbench

Entra en https://workbench.developerforce.com
 → Login.

Utilities → REST Explorer.

Asegura Content-Type: application/json.

----------------------------------------------------------------------------------------
Crear (POST)

URI: /services/apexrest/cases
Body:

{"Subject":"Test","Origin":"Web","Status":"New","Prioridad__c":"Media"}


Esperado: 201 y cuerpo {"id":"500..."}

----------------------------------------------------------------------------------------
Consultar (GET)

URI: /services/apexrest/cases/{id}
Esperado: 200 y JSON del Case.

----------------------------------------------------------------------------------------
Actualizar (PATCH)

URI: /services/apexrest/cases/{id}
Body (ejemplo):

{"Status":"Closed","Prioridad__c":"Media"}


Esperado: 204 sin cuerpo.

----------------------------------------------------------------------------------------
Eliminar (DELETE)

URI: /services/apexrest/cases/{id}
Esperado: 204 sin cuerpo.

----------------------------------------------------------------------------------------
Permisos y FLS:

Create: valida isCreateable() y usa stripInaccessible(CREATABLE). Si un campo está bloqueado por FLS → 400 (FLS blocked fields on create).

Read (GET): valida isAccessible() y usa stripInaccessible(READABLE).
Importante: si no tienes FLS de lectura sobre un campo (p. ej., Prioridad__c), ese campo no aparece en la respuesta; no es error.

Update: valida isUpdateable() y usa stripInaccessible(UPDATABLE). Si un campo no es editable por FLS → 400 (FLS blocked fields on update).

Delete: valida isDeletable().

----------------------------------------------------------------------------------------
Errores típicos:

400: faltan campos, valor de picklist inválido, o FLS bloquea campos en create/update.

404: id inexistente/no accesible.

500: JSON mal formado o error no controlado.

----------------------------------------------------------------------------------------