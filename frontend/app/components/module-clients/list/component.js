import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { jsonStringify, hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import translatePaths from 'freshservice/utils/translate-path-value';
import { TABLE_CONFIG } from 'freshservice/constants/clients/list-table-config';

import TCPRListComponent from 'freshservice/Class/components/tcpr/list';
import { MODULE_CONFIG } from 'freshservice/constants/clients/module-config';
import { CLIENT_FILTER_FORM } from 'freshservice/constants/clients/table-filter-form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { updateFilterFieldOptions, filerCustomFields } from 'freshservice/utils/clients/common';
import { dateFieldConfig } from 'freshservice/constants/common/form-callbacks/list';

export default class ClientsListComponent extends TCPRListComponent {
  @service intl;
  @service store;
  @service fetch;
  @service formservFormSchema;
  @service currentAccount;
  @service currentUser;
  @service moduleFields;
  @service store;
  @service('clients') clientsService;

  @tracked exportModalActive = false;
  @tracked exportModalType;
  @tracked showImportModal = false;
  @tracked importType;
  @tracked filterFormSchema;
  @tracked clientFormFieldsLoaded;

  moduleFieldAPICallInstance = null;
  globalWorkspaceId = GLOBAL_WORKSPACE_DISPLAY_ID;

  constructor() {
    const opts = {
      moduleConfig: MODULE_CONFIG,
      tableConfig: TABLE_CONFIG,
      moduleServiceName: 'clients',
      abilities: {
        canView: ['view_workspace'],
        canEdit: ['manage_workspace'],
        canCreateAndUpdateView: ['view_workspace'],
      },
      scopedAbilities: {},
      options: {
        isModuleFormFieldsNotRequired: true
      },
    };
    super(opts, ...arguments);
    this.fetchModuleFields();
  }

  async fetchModuleFields() {
    this.moduleFieldAPICallInstance =
      this.moduleFields.fetchModuleFields.perform('workspace');
    await this.moduleFieldAPICallInstance;
    this.setFormFieldsSchema();
  }

  @action
  toggleImportModal() {
    this.showImportModal = !this.showImportModal;
  }

  @action
  clickImport(type) {
    this.importType = type;
    this.toggleImportModal();
  }

  // transitionToRoute in controller with query params
	updateIndexPage(params = {}, view = null) {
		this.args?.updateIndexPage(params, view || this.args.modelView);
	}

  async customFetchModelContent(queryParams) {
    this.startRUMMetrics('clients_fetch_model_content');

    const sanitizedQueryParams = this.sanitizeQueryParams(queryParams);
    const model = await this.fetchWorkspaceModel(sanitizedQueryParams);

    this.addPrimaryContact(model);
    this.updateModelMetadata(model);

    this.stopRUMMetrics('clients_fetch_model_content');

    return model;
  }

  sanitizeQueryParams(queryParams) {
    const sanitizedParams = { ...queryParams };
    delete sanitizedParams['cache'];
    sanitizedParams['es_search'] = true;
    return sanitizedParams;
  }

  async fetchWorkspaceModel(queryParams) {
    return this.store.query('workspace', queryParams);
  }

  updateModelMetadata(model) {
    const meta = model?.meta;
    model.meta = {
      count: meta.total_items,
      has_next: meta.current_page < meta.total_pages, // `has_next` is true if current_page is less than total_pages
      offset: (meta.current_page - 1) * this.pagePerRecords, // Calculate offset based on the current page
    };
  }

  startRUMMetrics(metricName) {
    window.RUMMetricsTimer && window.RUMMetricsTimer.start(metricName);
  }

  stopRUMMetrics(metricName) {
    window.RUMMetricsTimer && window.RUMMetricsTimer.stop(metricName);
  }

  @action
  queryFormCallback(queryHash) {
    // update queryHash in localStorage/sessionStorage
    this.moduleService.viewQueryHash = jsonStringify(queryHash);

    // When view is applied
    // Always reset page to 1 on query change
    this.updateIndexPage({ ...this.queryParams, page: 1 });
    this.moveFocusToTableAfterDataLoad = true;
    this.moduleService.pageParamsPref = {
      ...(this.moduleService?.pageParamsPref || {}),
      page: 1,
    };
  }

  @action
  onFilterToggleInsert() {
    const filterToggleEl = document.querySelector('#view-query-form-trigger');
    hookDynamicBannerBasedCalc(filterToggleEl);
  }

  get filteredFields() {
    return this.filterFormSchema?.fields?.map((field) => {
      return { fieldName: field.name, fieldType: field.fieldType };
    });
  }

  get isModuleFieldsFetchPending() {
    return this.moduleFieldAPICallInstance?.isRunning ?? true;
  }

  /* Overrides for Client list */
  get isWorkspaceApplicable() {
    return false;
  }

  get filterDependenciesLoaded() {
    return (
      !this.moduleService.isViewLoading &&
      !this.isModuleFieldsFetchPending &&
      this.clientFormFieldsLoaded
    );
  }

  addPrimaryContact(model) {
    // Extract primary contact information from the client's metadata.
    model.forEach((client) => {
      if (client.pCFirstName || client.pCLastName) {
        client.primaryContact = {
          name: `${client.pCFirstName || ''} ${client.pCLastName || ''}`.trim(),
          email: client.pCEmail || null,
          phone: client.pCPhone || null
        };
      }
    });
  }

  async setFormFieldsSchema() {
    const clientFilterFormFields = this.getTranslatedClientFilterFormFields();
    const customClientFormFields = this.getCustomClientFormFields();
    const mergedClientFormFields = [...clientFilterFormFields.fields, ...customClientFormFields];

    const schema = this.buildFieldsSchema(mergedClientFormFields);

    this.updateSchemaOptions(schema);

    this.filterFormSchema = { ...clientFilterFormFields, fields: schema.fields };
    this.clientFormFieldsLoaded = true;
  }

  updateSchemaOptions(schema) {
    updateFilterFieldOptions(schema, this.intl);
    this.applyDateFieldConfig(schema);
  }

  getTranslatedClientFilterFormFields() {
    return translatePaths(CLIENT_FILTER_FORM, this.intl);
  }

  getCustomClientFormFields() {
    return filerCustomFields(
      this.moduleFieldsService['workspaceFormFields']?.filterBy(
        'default',
        false
      )
    );
  }

  buildFieldsSchema(clientFilterFormFields) {
    const options = {
      defaultFieldMap: this.formservFormSchema.FIELD_MAP,
      removeDefaultPrefixForCustomFields: false,
      appendPrefixForCustomFields: '',
      isEdit: false,
      callbacks: {},
      fieldConfig: {
        status: {
          allowNull: false,
          multiple: true,
        },
        created_at: {
          allowNull: false,
        },
      },
    };

    return fieldsBuilder(
      clientFilterFormFields,
      this.intl,
      this.currentAccount,
      this.currentUser,
      null,
      null,
      this.formservFormSchema.fieldCallback.bind(this, options)
    );
  }

  applyDateFieldConfig(schema) {
    schema.fields[1] = dateFieldConfig(schema.fields[1], this.currentUser, this.intl);
  }
  
  @action
  openExportModal(modalType = null, dropdown) {
    this.args.openExportModal(modalType);

    if(dropdown) {
      dropdown.actions?.close?.();
    }
  }
}
