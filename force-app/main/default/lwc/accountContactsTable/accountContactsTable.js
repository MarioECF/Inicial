/**
 * @file        accountContactsTable.js
 * @description LWC para listar Contactos relacionados con una Cuenta con búsqueda,
 *              ordenación y paginación (lógica en Apex). Incluye botón de actualización
 *              y control interno antirebote para evitar clics duplicados.
 * @author      @MarioECF
 * @see         ContactPaginationController.getContactsPaginated
 */

import { LightningElement,api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getContactsPaginated from '@salesforce/apex/ContactPaginationController.getContactsPaginated';

export default class AccountContactsTable extends LightningElement {
  /**
   * Id del registro de Account. Lightning lo inyecta automáticamente cuando
   * el componente se coloca en una Record Page de Account.
   */
   @api recordId;

  /**
   * Datos mostrados en la tabla.
   * la referencia; se mantiene por explicitud.
   */
   contacts = []; 

  /** Totales devueltos por Apex para construir UI (paginación). */
  totalRecords = 0;
  totalPages = 0;

  /** Estado de paginación cliente → se envía a Apex en cada llamada. */
  pageNumber = 1;
  pageSize = 15;

  /** Estado de filtro/orden → se envía a Apex. */
  searchKey = '';
  sortBy = 'Name';
  sortDirection = 'ASC';

  /**
   * Flag **interno** (no reactivo) que evita acciones concurrentes (doble clic)
   * sin afectar la UI (no deshabilita botones ni muestra spinners).
   * - Ventaja: no “parpadea” visualmente.
   * - Inconveniente: el usuario no ve feedback de carga (diseño intencional).
   */
  busy = false;

  /**
   * Definición de columnas del lightning-datatable.
   *  Nombre, Cargo, Correo.
   */
  columns = [
    { label: 'Nombre', fieldName: 'Name', sortable: true },
    { label: 'Cargo',  fieldName: 'Title', sortable: true },
    { label: 'Correo', fieldName: 'Email', type: 'email', sortable: true }
  ];

  /**
   * Ciclo de vida: al cargar el componente se realiza la primera obtención de datos.
   */
  connectedCallback() {
    this.loadData();
  }

  /**
   * Llama a Apex para traer la página actual de contactos según el estado local.
   * Implementa un guard-clause con `busy` para evitar llamadas simultáneas.
   * - Actualiza `contacts`, `totalRecords` y `totalPages`.
   * - En caso de error, deja el estado en valores “seguros”.
   */
  isLoading = false;
  async loadData() {
    if (this.busy) return;
    this.busy = true;
    this.isLoading = true;
    try {
      const res = await getContactsPaginated({
        accountId:      this.recordId,
        pageSize:       this.pageSize,
        pageNumber:     this.pageNumber,
        searchKey:      this.searchKey,
        sortBy:         this.sortBy,
        sortDirection:  this.sortDirection
      });

      this.contacts     = res?.contacts ?? [];
      this.totalRecords = res?.totalRecords ?? 0;
      this.totalPages   = res?.totalPages ?? 1;

    } catch (e) {
      // Log mínimo; en un proyecto real podrías registrar en un logger centralizado.
      // eslint-disable-next-line no-console
      console.error(e);
      this.contacts     = [];
      this.totalRecords = 0;
      this.totalPages   = 1;
    } finally {
      this.busy = false;
      this.isLoading = false;
    }
  }

  /**
   * Acción de “Actualizar” en el card:
   * - Repite la llamada a Apex con los filtros/estado actuales.
   * - Muestra toast de éxito o error.
   * - Mantiene el mismo patrón de `busy` para evitar spam de clics.
   */
  async refreshNow() {
    if (this.busy) return;
    this.busy = true;
    this.pageNumber = 1; // Resetea a página 1 al refrescar.
    this.isLoading = true;
    try {
      const res = await getContactsPaginated({
        accountId:      this.recordId,
        pageSize:       this.pageSize,
        pageNumber:     this.pageNumber,
        searchKey:      this.searchKey,
        sortBy:         this.sortBy,
        sortDirection:  this.sortDirection
      });

      this.contacts     = res?.contacts ?? [];
      this.totalRecords = res?.totalRecords ?? 0;
      this.totalPages   = res?.totalPages ?? 1;

      this.dispatchEvent(new ShowToastEvent({
        title:   'Actualizado',
        message: 'Contactos recargados con los filtros actuales.',
        variant: 'success'
      }));

    } catch (e) {
      const message = e?.body?.message || e?.message || 'No se pudieron actualizar los contactos.';
      this.dispatchEvent(new ShowToastEvent({
        title:   'Error',
        message,
        variant: 'error'
      }));
    } finally {
      this.busy = false;
      this.isLoading = false;
    }
  }

  /* =========================
   *   Getters de la plantilla
   * ========================= */

  /** Indica si hay filas para renderizar en la tabla. */
  get hasData() {
    return Array.isArray(this.contacts) && this.contacts.length > 0;
  }

  /** Deshabilita “Anterior” en la primera página. */
  get isPrevDisabled() {
    return this.pageNumber <= 1;
  }

  /** Deshabilita “Siguiente” en la última página. */
  get isNextDisabled() {
    return this.pageNumber >= this.totalPages;
  }

  /* =========================
   *     Acciones de UI
   * ========================= */

  /**
   * Ir a la página anterior:
   * - Respeta bordes (no baja de 1) y estado busy.
   * - Llama a `loadData()` para traer la página previa desde Apex.
   */
  prevPage = () => {
    if (this.isPrevDisabled || this.busy) return;
    this.pageNumber -= 1;
    this.loadData();
  };

  /**
   * Ir a la página siguiente:
   * - Respeta bordes (no supera totalPages) y estado busy.
   * - Llama a `loadData()` para traer la página siguiente desde Apex.
   */
  nextPage = () => {
    if (this.isNextDisabled || this.busy) return;
    this.pageNumber += 1;
    this.loadData();
  };

  /**
   * Ordenación por columna:
   * - Actualiza `sortBy` y `sortDirection` con lo que emite lightning-datatable.
   * - Resetea a la página 1 para coherencia UX.
   * - Evita reentradas si `busy` es true.
   */
  handleSort(event) {
    if (this.busy) return;

    const { fieldName, sortDirection } = event.detail;
    this.sortBy        = fieldName;
    this.sortDirection = (sortDirection || 'asc').toUpperCase();
    this.pageNumber    = 1;

    this.loadData();
  }

  /**
   * Búsqueda por nombre:
   * - Actualiza `searchKey` y resetea a la página 1.
   * - Evita reentradas si `busy` es true.
   * - Reconsulta a Apex con el nuevo filtro.
   */
  handleSearchChange(event) {
    if (this.busy) return;

    this.searchKey   = (event.target.value || '').trim();
    this.pageNumber  = 1;

    this.loadData();
  }
}
