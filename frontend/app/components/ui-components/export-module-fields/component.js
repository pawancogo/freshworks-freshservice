// Default Imports
import Component from '@glimmer/component';

// Imports
import { tracked } from '@glimmer/tracking';
import moment from 'moment';
import { task } from "ember-concurrency";
import { isEmpty, isPresent } from '@ember/utils';
import { action, set, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { run } from '@ember/runloop';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { reads } from 'macro-decorators';
import { A } from '@ember/array';
import { pluralize } from 'ember-inflector';

// Utils
import FieldUtils from 'freshservice/utils/field-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import exportFieldsBuilder from 'freshservice/utils/export-fields-builder';

import { modifyOutgoingPayload,
		handleAnyValueInPayload,
		modifyOutgoingAdvancedQueryHashPayload,
		getProcessedWorkspaceId } from 'freshservice/utils/module-view';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { getMinDate, getMaxDate, helpdeskDateFormats } from 'freshservice/constants/date-time';
// Constants
import {
    STATUS_OPTIONS, RANGE_OPTIONS,
    EXPORT_FORMAT_TYPES, DEFAULT_EXPORT_OPTION,
    EXPORT_EXCLUDED_FIELDS,
    EXPORT_FIELDS_NAME_ALIAS,
    EXPORT_IGNORED_FIELDS,
    DEFAULT_SELECTED_FIELDS,
    MULTI_WORKSPACE_MODE_DEFAULT_SELECTED_FIELDS,
    EXPORT_MULTI_FIELD_MAPPING,
    SET_DATE_FIELDS,
    EXPORT_SET_DATE_FIELDS } from "freshservice/constants/common/export_module_fields";
import { TCPR_MODULES } from 'freshservice/constants/workload-admin-settings';

const exportFieldValidations = buildValidations({
    'dateRange.from': validator('presence', true),
    'dateRange.to': validator('presence', true)
});

const exportSetDateFieldValidations = buildValidations({
    'exportStartDate': validator('presence', {
        presence: true,
        messageKey: 'fs.validation.date_time_errors.dates_mandatory'
    }),
    'exportEndDate': {
        validators: [
            validator('presence', {
                presence: true,
                messageKey: 'fs.validation.date_time_errors.dates_mandatory'
            }),
            validator('date', {
                before: computed('model.{exportStartDate,exportEndDate}', function () {
                    return moment(this.model.exportStartDate).isAfter(this.model.exportEndDate);
                }),
                messageKey: 'fs.validation.date_time_errors.on_or_after_start_date'
            })
        ]
    }
})

const WS_REQUIRED_MODULES_IN_EXPORT = ['ticket', 'problem', 'change', 'release'];

export default class UiComponentsExportModuleFieldsComponent extends Component {
    @service store;
    @service intl;
    @service fetch;
    @service moment;
    @service flashMessages;
    @service currentAccount;
    @service('module-fields') moduleFieldsService;
    @reads('args.hasExportEnhancements') hasExportEnhancement;

    nestedCheckedFields             = {};
    parentCheckedFields             = {};
    totalFieldsCount                = 0;
    config                          = this.args.config;
    isTicketModule                  = this.config.module === 'ticket';
    isTcprModule                    = TCPR_MODULES.includes(this.config.module);
    filterModel                     = DEFAULT_EXPORT_OPTION;
    statusOptions                   = STATUS_OPTIONS[this.config.module];
    excludedFieldsByModule          = EXPORT_EXCLUDED_FIELDS[this.config.module];
    rangeOptions                    = RANGE_OPTIONS;
    exportSetDateFields             = EXPORT_SET_DATE_FIELDS;
    selectDateOption                = this.rangeOptions.setDate.id;
    modalTitle                      = this.intl.t(`fs.common.export_fields.${this.config.module}`);
    dateFormat                      = helpdeskDateFormats[this.currentAccount.dateFormat];
    exportFormatOptions             = translatePaths(EXPORT_FORMAT_TYPES, this.intl);
    exportFieldNameAlias            = this.args.fieldNameAlias || EXPORT_FIELDS_NAME_ALIAS[this.config.module];
    exportAsLabel                   = `${this.intl.t('fs.common.export_fields.export_as')} :`;

    @tracked fields;
    @tracked formSchema;
    @tracked selectedFieldsCount    = 0;
    @tracked hasFieldSelection      = false;
    @tracked model                  = {};
    @tracked isSelectAllChecked     = false;
    @tracked selectedStatusOption   = this.statusOptions?.created_at?.id;
    @tracked selectedRangeOption    = this.isArchivedFilterView? this.rangeOptions.setDate.id : this.rangeOptions.lastMonth.id;
    @tracked selectedStatusLabel    = this.intl.t(`${this.statusOptions?.created_at?.label}`);
    @tracked selectedRangeLabel     = this.intl.t(`${this.isArchivedFilterView? this.rangeOptions.setDate.label: this.rangeOptions.lastMonth.label}`);
    @tracked dateFields             = SET_DATE_FIELDS;
    @tracked dateFieldOption        = {};

    isWsRequiredModule = WS_REQUIRED_MODULES_IN_EXPORT.includes(this.config.module);
    get isExportFieldsLoading() {
        return this.moduleFieldsService.fetchModuleFields.isRunning ||
        this.fetchExportFields.isRunning;
    }

    get selectedView() {
        return this.args.selectedFilter;
    }

    get isArchivedFilterView() {
        return this.currentAccount.hasTempFeature('archived_ticket_export') && this.selectedView.id === 'archived_tickets';
    }

    get startDateValidation() {
        return this.filterModel.validations.attrs.exportStartDate.messages;
    }

    get endDateValidation() {
        return this.filterModel.validations.attrs.exportEndDate.messages;
    }

    get filterEntityByText() {
        return this.isTicketModule
            ? this.intl.t('fs.common.export_fields.filter_tickets_by') //TODO: [FS-132789] this can be removed once translations for problem is done 'fs.tcpr_common.export_fields.filter_entities_by'
            : this.intl.t(`fs.common.export_fields.filter_${this.config.module}s_by`)
    }

    constructor() {
        super(...arguments);
        this.moduleService = getOwner(this).lookup(`service:${pluralize(this.config.module)}`);
        this.filterModel = EmberObject
        .extend(this.filterModel)
        .reopen(this.hasExportEnhancement ? exportSetDateFieldValidations : exportFieldValidations)
        .create(getOwner(this).ownerInjection());
        this.fetchExportFields.perform();
    }

    setDateFieldOption() {
        this.dateFieldOption = {
            allowClear: false,
            translations: {
                cancel: this.intl.t('fs.common.cancel'),
                update: this.intl.t('fs.common.update'),
                clear: this.intl.t('fs.common.clear'),
                month: this.intl.t('fs.common.month'),
                year: this.intl.t('fs.common.year')
            },
            defaultValue: {
                from: this.moment.moment().subtract(1, 'months').startOf('day').locale('en').toISOString(),
                to: this.moment.moment().startOf('day').locale('en').toISOString()
            },
            minDate: getMinDate(2011),
            maxDate: getMaxDate(),
            dateFormat: this.dateFormat
        };
    }

    @(task(function* () {
        const formFieldModel = `${this.config.module}-form-field`;
        let fields = yield (this.args.exportFieldList || this.store.peekAll(formFieldModel));

        this.setDateFieldOption();

        if (isEmpty(fields)) {
            try {
                fields = yield this.store.findAll(formFieldModel);
            } catch {
                this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
                fields = [];
            }
        }
        if(fields) {
            let customFields = this.getFilteredFields(fields, false);
            let defaultFields = this.getFilteredFields(fields, true);

            if(this.args.additionalFields?.length) {
                defaultFields = [...defaultFields, ...this.args.additionalFields];
            }

            // this variable contains extra variables which is needed to construct export fields builder
            const extras = {
                isTcprModule: this.isTcprModule,
                isTicketModule: this.isTicketModule,
            };

            this.formSchema = exportFieldsBuilder(
                defaultFields, customFields, this.intl, this.config.module,
                this.exportFieldNameAlias, extras
            );
        }
        this.getTotalFieldsCount();
        this.getSelectedFields();
        this.updateModalHeight(); // applicable on form schema update

        // we using run since computed is not tracking object's property value updation and facing issues in nested checkbox
        run.next(() => {
            // applicable for initial load
            // Setting up height for modal body to split flex columns
            this.updateModalHeight();
            this.selectedFieldsCount = this.checkedFieldsCount();
            this.hasFieldSelection = this.selectedFieldsCount < this.totalFieldsCount;
        });
    }).restartable())
    fetchExportFields;


    // Getting fields column names from list page and setting those fields as default selected fields in sidepanel
    getSelectedFields() {
        this.model = Object.assign({}, this.args.defaultSelectedFields || DEFAULT_SELECTED_FIELDS[this.config.module] || {});

        if(this.currentAccount.isMultiWorkspaceMode) {
            this.model = Object.assign(this.model, MULTI_WORKSPACE_MODE_DEFAULT_SELECTED_FIELDS[this.config.module] || {});
        }

        this.args.selectedHeaders.forEach((field) => {

            // Module specific values
            const IGNORED_FIELDS = EXPORT_IGNORED_FIELDS[this.config.module] || A([]);
            const MULTI_FIELD_MAPPING = EXPORT_MULTI_FIELD_MAPPING[this.config.module] || {};
            const isValidField = !IGNORED_FIELDS.includes(field.name);

            const setModelValueAndHandleNestedFields = (field, fieldName) => {
                this.model[fieldName] = true;

                if(field.isNestedChildField) {
                    this.setDefaultNestedFiledValue(fieldName);
                }
                if(field.nested && field.nested.length && field.selected) {
                    this.parentCheckedFields[fieldName] = true;
                }
            };

            if(isValidField) {
                // Some columns have two fields in the same column so we had mapping for it
                if(field.default) {
                    if(this.isTcprModule && Object.keys(MULTI_FIELD_MAPPING).includes(field.name)) {
                        MULTI_FIELD_MAPPING[field.name].forEach((nameAlias) => (this.model[nameAlias] = true));
                    } else {
                        const fieldName = this.exportFieldNameAlias?.[field.name] || field.name;
                        setModelValueAndHandleNestedFields(field, fieldName);
                    }

                } else { // Custom fields
                    let fieldName = field.name;
                    if(this.isTcprModule) {
                        fieldName = field.key.split('.')[1];
                        fieldName = `cf_${fieldName}`;
                    }
                    setModelValueAndHandleNestedFields(field, fieldName);
                }
            }
        });

        /*
          TEMP HACK :
          -----------
          - The following hack is implemented for legacy-compatibility in PCR modules for the `Workspace` column
          - Not applicable to Tickets, as legacy and ember responses are in sync

          Workspace data format in the PCR responses :
          ---------------------------------------------
          1. Headers API : [{ key: 'workspace_id', name: 'workspace', ... }, ...]

          2. List page API: [{ workspace_id: x, ... }, ...]
              - For table render, the response attrs are matched against the `key`in the headers API, to fill corresponding cell data.
              - Since response attr is `workspace_id` and header key is `workspace_id`, it works fine

          3. Form Fields API : [{ name : 'workspace_id', ... }, ...]
              - For export fields side modal, the values of `name` attr in the form fields and headers API SHOULD MATCH, for pre-selection.
              - BUT, there is a MISMATCH in case of PCR modules, as `name` in the form fields DOESN'T MATCH `name` in the headers response,
              - This happens due to legacy-compatibility requirement. Legacy Table UI works fine with the current mismatch setup itself.
              - To avoid DB migration or legacy UI code change, this temp code hack is added on the Ember side.

          Once the legacy is deprecated and the `name` value in headers API may get changed to `workspace_id` to match with that of form fields,
          from BE side.

          In that case, this temp code hack can be removed, as we have already added proper alias for `workspace_id` => `workspace_name`
        */
        if (!this.isTicketModule && isPresent(this.model?.workspace)) {
            delete this.model.workspace;
        }
    }

    setDefaultNestedFiledValue(fieldName){
        this.nestedCheckedFields[fieldName] = true;
    }

    // Setting up height for modal body to split flex columns
    updateModalHeight(){
        const dom = document.querySelector('.export-fields-modal .fieldset-wrapper');
        dom && (dom.style.height = this.totalFieldsCount * 24 +'px');
    }

    // Splitting custom fields and default fields
    getFilteredFields(allFields, isDefaultField){
        let fields = {};
        const excludedFields = this.args.exportExcludedFields;
        fields = allFields.filter(field => field.defaultField === isDefaultField && (excludedFields ? !excludedFields.has(field.name) : true));
        /*
            - Removing custom_content for Ticket and Change module alone as Problem and Release does't support this field
            - Removing requester field as requester_name and requester_email is added from constants
        */
        if(this.isTicketModule) {
            if(isDefaultField) {
                fields = fields.filter(field => field.fieldType != this.excludedFieldsByModule?.requester);
            } else {
                fields = fields.filter(field => field.fieldType != this.excludedFieldsByModule?.customContent);
            }
        } else if (this.config.module === 'change' && !isDefaultField) {
            fields = fields.filter(field => field.fieldType != this.excludedFieldsByModule?.customContent);
        }
        return fields;
    }

    getTotalFieldsCount() {
        let fieldsCount = this.formSchema.fields.length;
        this.formSchema.fields.forEach(field => {
            if(field.isNestedField) {
                fieldsCount += field.fields.length;
            }
        });
        this.totalFieldsCount = fieldsCount;
    }

    /*
        - Generating object as expected from backend
          ex: export_fields{ default_fields: {'ticket_type':'Type'}, custom_fields: { custom_name: "Label" }}
        - Pushing nested fields data
    */
    getFormData() {
        let selectedDefaultFields = {};
        let selectedCustomFields = {};
        let allSelectedFields = {};
        let fieldName;

        this.formSchema.fields.map(field => {
            if((field.name in this.model) && this.model[field.name]) {
                if(field.isDefaultField) {
                    // field label for constant fields
                    selectedDefaultFields[field.name] = field.label;
                } else {
                    fieldName = this.isTcprModule ? field.name.slice(3) : field.name;
                    if (this.config.module === 'change' && fieldName.startsWith('cfp_')) {
                        fieldName = `plan__${fieldName}`;
                    }
                    selectedCustomFields[fieldName] = field.value;
                }
            }
            if(field.isNestedField) {
                field.fields.forEach(nestedField => {
                    if((nestedField.name in this.model) && this.model[nestedField.name] ){
                        if(field.isDefaultField) {
                            selectedDefaultFields[nestedField.name] = nestedField.value;
                        } else {
                            fieldName = this.isTcprModule ? nestedField.name.slice(3) : nestedField.name;
                            selectedCustomFields[fieldName] = nestedField.value;
                        }
                    }
                });
            }
        });

        allSelectedFields.default_fields = selectedDefaultFields;
        allSelectedFields.custom_fields = selectedCustomFields;
        return allSelectedFields;
    }

    checkedFieldsCount() {
        let fields = Object.values(this.model);
        return fields.filter( value => value).length;
    }

    getWorkspaceId(queryHash){
        let workspace = queryHash.find(field => field.condition === 'workspace_id')?.value;
				return getProcessedWorkspaceId(workspace, this.currentAccount, this.config.module);
    }

    updateNestedFields(field, checked){
      let isParentValueUpdated = this.parentCheckedFields[field.propertyName];

        field.nestedFieldIds.forEach(nestedField => {
            // handling normal nested header fields click
            if(!this.nestedCheckedFields[nestedField] && !this.parentCheckedFields[field.propertyName]) {
                set(this.model, nestedField, checked);
            } else if((checked && this.parentCheckedFields[field.propertyName])) {
                // Resetting parent checkbox value after initial load
                isParentValueUpdated = false;
            } else if((checked && this.nestedCheckedFields[nestedField])) {
                // Resetting child nested selected field value after initial load
                set(this.model, nestedField, checked);
                this.nestedCheckedFields[nestedField] = false;
            }
        });
        // Updating parent field value after loop to avoid conflicts
        this.parentCheckedFields[field.propertyName] = isParentValueUpdated;
    }

    @action
    dateCalendar() {
        //dummy action for date range field
    }

    // Setting up current selected value and handling selected options in filter dropdown
    @action
    setSelectedOption(selectedOpt, menuType, dropdown) {
        if(menuType === 'range') {
            // reset input when ever range is selected
            if(this.hasExportEnhancement) {
                set(this, 'filterModel.exportStartDate', null),
                set(this, 'filterModel.exportEndDate', null)
            }
            else {
                set(this, 'filterModel.dateRange', null)
            }

            this.selectedRangeOption = this.rangeOptions[selectedOpt].id;
            this.selectedRangeLabel = this.intl.t(this.rangeOptions[selectedOpt].label);
        } else {
            this.selectedStatusOption = this.statusOptions?.[selectedOpt]?.id;
            this.selectedStatusLabel = this.intl.t(this.statusOptions?.[selectedOpt]?.label);
        }
        dropdown.actions.close();
    }

    getStateFilterParam(module, selectedStatusOption) {
        if(module === 'ticket') {
            return { ticket_state_filter: selectedStatusOption };
        }
        // for PCR module
        return { state_filter: selectedStatusOption };
    }

	getSelectedViewOptions(module) {
		if(module !== 'ticket') {
			return {};
		}

		return {
			selected_filter_view: {
				id: this.selectedView.id,
				name: this.selectedView.name,
				is_additional_filters_applied: this.selectedView.hasDirtyAttributes,
			}
		};
	}

    ensureWorkspaceInQueryHash(queryHash) {
        if (this.config.module !== 'ticket' || !Array.isArray(queryHash)) {
            return queryHash;
        }
        if (queryHash.some(f => f.condition === 'workspace_id')) {
            return queryHash;
        }
        const wsId = getProcessedWorkspaceId(undefined, this.currentAccount, this.config.module);
        return [
            {
                condition: 'workspace_id',
                operator: 'is',
                value: String(wsId),
                type: 'default'
            },
            ...queryHash
        ];
    }

    // Data posting part
    @(task(function* () {
        let selectedFields = this.getFormData();
        let fromDate, toDate;
        //validation for date range picker
        if(this.selectedRangeOption === this.selectDateOption) {
            let { validations } = yield this.filterModel.validate();
            if(!validations.isValid) {
                set(this.filterModel, 'hasErrors', true);
                return;
            }
            if(this.hasExportEnhancement){
                fromDate = this.filterModel.exportStartDate
                toDate =this.filterModel.exportEndDate
            } else {
                fromDate = this.filterModel.dateRange.from;
                toDate = this.filterModel.dateRange.to;
            }

            fromDate = this.moment.moment(fromDate).locale('en').format();
            toDate = this.moment.moment(toDate).locale('en').format();

        }
        // If the onExportCallback is present
        if(this.args.onExportCallback) {
            this.args.onExportCallback({
                format: this.filterModel.export_format,
                export_fields: selectedFields.default_fields,
                custom_fields: selectedFields.custom_fields
            });
            return;
        }

        let filterQueryHash = null, advancedFilterQueryHash = null, workspaceId = null;

        //If advanced filters is applied or ( in saved advanced filter where basic filter is not applied )
        if( this.args.hasAdvancedFiltersFeature &&
            (
                !isEmpty(this.moduleService.viewAdvancedQueryHash) ||
                (isEmpty(this.moduleService.viewQueryHash) && !isEmpty(this.selectedView.advancedQueryHash))
            )
        ) {
            advancedFilterQueryHash = {};
            ['all', 'any'].forEach(key => {
                if (this.selectedView.advancedQueryHash[key]) {
										let queryHash = deepCloneNestedObject(this.selectedView.advancedQueryHash[key]);
                    advancedFilterQueryHash[key] = FieldUtils.handlePrefixPostProcessing(queryHash, false);
                }
            });

            modifyOutgoingAdvancedQueryHashPayload(advancedFilterQueryHash, this.currentAccount, this.config.module);
        }
        else {
            // when using Spread Operator or Object.assign it makes changes to reference object itself as deep cloning problem
						filterQueryHash = deepCloneNestedObject(this.selectedView.queryHash);
            filterQueryHash = FieldUtils.handlePrefixPostProcessing(filterQueryHash, false);

            modifyOutgoingPayload(filterQueryHash, this.currentAccount, this.config.module);
            filterQueryHash = handleAnyValueInPayload(filterQueryHash);
            filterQueryHash = this.ensureWorkspaceInQueryHash(filterQueryHash);
        }

      if (this.selectedFieldsCount >= 1) {
            let paramsBody = {
                format              : this.filterModel.export_format,
                start_date          : fromDate,
                end_date            : toDate,
                date_filter         : this.selectedRangeOption,
                export_fields       : selectedFields.default_fields,
                custom_fields       : selectedFields.custom_fields,
                data_hash           : filterQueryHash,
                ...this.getStateFilterParam(this.config.module, this.selectedStatusOption),
                ...this.getSelectedViewOptions(this.config.module)
            };

            if(this.isWsRequiredModule && this.currentAccount.isMultiWorkspaceMode){
                workspaceId =  advancedFilterQueryHash?.['all'] ? this.getWorkspaceId(advancedFilterQueryHash['all']) : this.getWorkspaceId(filterQueryHash)
                paramsBody['workspace_id'] = +workspaceId
            }

            if(this.args.hasAdvancedFiltersFeature) {
                paramsBody['advanced_data_hash'] = advancedFilterQueryHash;
            }
            if (this.isArchivedFilterView) {
                paramsBody['filter_name'] = 'archived_tickets';
            }

            this.fetch.request(this.config.API.exportFieldsURL, {
                method: 'POST',
                body: paramsBody
            }).then(() => {
                this.flashMessages.success(this.intl.t('fs.common.export_fields.success_msg'));
            }).catch((error) => {
                let errmsg = this.intl.t('fs.common.export_fields.export_limit_exceed_msg');
                if(error?.message === errmsg) {
                    this.flashMessages.danger(errmsg);
                } else if (error?.code === 'access_denied'){
                    this.flashMessages.danger(this.intl.t('fs.errors.access_denied'));
                } else {
                    this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
                }
            });
        }
        this.args.callback(false);
    }).drop())
    exportFields;

    // Individual checkbox click handling
    @action
    checkboxClick( model, fieldName, isSelected, field){
        set(this.model, fieldName, isSelected);
        run.next(() => {
            if(field && field.fieldOptions?.showDependentField && !field.isDependentField) {
                this.updateNestedFields(field, isSelected)
            }
            this.selectedFieldsCount = this.checkedFieldsCount();
            this.hasFieldSelection = this.selectedFieldsCount != 0 && this.selectedFieldsCount < this.totalFieldsCount;
            this.isSelectAllChecked = this.selectedFieldsCount === this.totalFieldsCount;
        });
    }

    @action
    toggleSelectAll(element) {
        let updatedSelectedFields = {};
        let isAllFieldsSelected = element.target.checked;
        //Updating each field value to True or False on select-all checkbox click
        this.formSchema.fields.forEach((item) => {
            updatedSelectedFields[item.name] = isAllFieldsSelected;
        });
        this.model = updatedSelectedFields;
        // Updating select all checkbox state and selected fields count
        run.next(() => {
            this.isSelectAllChecked = isAllFieldsSelected;
            if(isAllFieldsSelected) {
                this.selectedFieldsCount = this.checkedFieldsCount();
            } else {
                this.selectedFieldsCount = 0;
            }
        });
    }
}
