/**
 * @file        accountContactsTable.js
 * @description LWC para listar contactos relacionados con una cuenta aplicando
 *              filtrado, orden y paginacion apoyados en Apex.
 */

import { LightningElement, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getContactsPaginated from '@salesforce/apex/ContactPaginationController.getContactsPaginated';

export default class AccountContactsTable extends LightningElement {
  /** Id del registro de Account inyectado por la plataforma. */
  @api recordId;

  /**
   * Datos que renderiza la tabla. Se reasignan en bloque para facilitar
   * los resets de estado.
   */
  contacts = [];

  /** Totales utilizados para la UI de paginacion. */
  totalRecords = 0;
  totalPages = 1;

  /** Estado de paginacion que viaja a Apex. */
  pageNumber = 1;
  pageSize = 15;

  /** Estado de filtro y orden que viaja a Apex. */
  searchKey = '';
  sortBy = 'Name';
  sortDirection = 'ASC';

  /**
   * Identificador incremental para descartar respuestas que lleguen fuera
   * de orden cuando el usuario lanza acciones en cadena.
   */
  lastRequestId = 0;

  /** Configuracion de columnas del lightning-datatable. */
  columns = [
    { label: 'Nombre', fieldName: 'Name', sortable: true },
    { label: 'Cargo', fieldName: 'Title', sortable: true },
    { label: 'Correo', fieldName: 'Email', type: 'email', sortable: true }
  ];

  /** Flag reactivo para mostrar el spinner. */
  isLoading = false;

  /** Primera carga de datos al conectar el componente. */
  connectedCallback() {
     this.loadData();
  }

  /**
   * Consulta Apex y sincroniza el estado local.
   * - resetPage: fuerza pageNumber = 1 antes de consultar.
   * - showToast: muestra feedback tras completar la accion.
   */
  async loadData({ resetPage = false, showToast = false } = {}) {
    if (resetPage) {
      this.pageNumber = 1;
    }

    const requestId = ++this.lastRequestId;
    this.isLoading = true;

    try {
      const response = await getContactsPaginated({
        accountId: this.recordId,
        pageSize: this.pageSize,
        pageNumber: this.pageNumber,
        searchKey: this.searchKey,
        sortBy: this.sortBy,
        sortDirection: this.sortDirection
      });

      if (requestId !== this.lastRequestId) {
        return;
      }

      this.contacts = response?.contacts ?? [];
      this.totalRecords = response?.totalRecords ?? 0;
      const resolvedTotalPages = Math.max(response?.totalPages ?? 0, 1);
      this.totalPages = resolvedTotalPages;
      this.pageNumber = Math.min(Math.max(this.pageNumber, 1), resolvedTotalPages);

      if (showToast) {
        this.dispatchEvent(
          new ShowToastEvent({
            title: 'Actualizado',
            message: 'Contactos recargados con los filtros actuales.',
            variant: 'success'
          })
        );
      }
    } catch (error) {
      if (requestId !== this.lastRequestId) {
        return;
      }

      console.error(error);
      this.contacts = [];
      this.totalRecords = 0;
      this.totalPages = 1;
      this.pageNumber = 1;

      if (showToast) {
        const message = error?.body?.message || error?.message || 'No se pudieron actualizar los contactos.';
        this.dispatchEvent(
          new ShowToastEvent({
            title: 'Error',
            message,
            variant: 'error'
          })
        );
      }
    } finally {
      if (requestId === this.lastRequestId) {
        this.isLoading = false;
      }
    }
  }

  /** Handler del boton Actualizar. */
  async refreshNow() {
    await this.loadData({ resetPage: true, showToast: true });
  }

  /** Indica si hay filas para renderizar en la tabla. */
  get hasData() {
    return Array.isArray(this.contacts) && this.contacts.length > 0;
  }

  /** Controla la visibilidad del estado vacio. */
  get showEmptyState() {
    return !this.isLoading && !this.hasData;
  }

  /** Boton Anterior habilitado unicamente desde la pagina 2. */
  get isPrevDisabled() {
    return this.pageNumber <= 1;
  }

  /** Boton Siguiente deshabilitado en la ultima pagina disponible. */
  get isNextDisabled() {
    return this.pageNumber >= this.totalPages;
  }

  /** Ir a la pagina anterior y refrescar datos. */
  prevPage = () => {
    if (this.isPrevDisabled) {
      return;
    }

    this.pageNumber -= 1;
     this.loadData();
  };

  /** Ir a la pagina siguiente y refrescar datos. */
  nextPage = () => {
    if (this.isNextDisabled) {
      return;
    }

    this.pageNumber += 1;
     this.loadData();
  };

  /**
   * Ordenacion por columna.
   * Lightning-datatable emite direction en minusculas; se normaliza a mayusculas.
   */
  handleSort(event) {
    const { fieldName, sortDirection } = event.detail;
    this.sortBy = fieldName;
    this.sortDirection = (sortDirection || 'asc').toUpperCase();
    this.pageNumber = 1;

     this.loadData();
  }

  /** Filtro por nombre con reset de pagina. */
  handleSearchChange(event) {
    const nextValue = (event.target.value || '').trim();
    if (nextValue === this.searchKey) {
      return;
    }

    this.searchKey = nextValue;
    this.pageNumber = 1;

     this.loadData();
  }
}
