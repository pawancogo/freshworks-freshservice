/* eslint-disable no-console */
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { A } from '@ember/array';
import { assert } from '@ember/debug';
import { run } from '@ember/runloop';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, set, get, computed, notifyPropertyChange } from '@ember/object';
import { sendEvent } from '@ember/object/events';
import { inject as service } from '@ember/service';
import { camelize, decamelize, capitalize } from '@ember/string';
import { isPresent, isEmpty, isEqual } from '@ember/utils';
import { storageFor } from 'ember-local-storage';

import { pluralize } from 'ember-inflector';
import { equal, reads } from 'macro-decorators';
import { task, timeout } from 'ember-concurrency';
import { buildValidations, validator } from 'ember-cp-validations';
import { mergeD42Ids, transformToD42ModelFormatWithObjects, transformAssetsToModelFormat, extractIdsFromAssociatedCisAndServicesIds, transformD42Response, fetchD42ConfigItems } from 'freshservice/utils/d42-ci-helper';
import { D42_CATEGORY_TO_ATTR, D42_PAYLOAD_TO_ATTR_MAP } from 'freshservice/constants/d42';
import { ALERT_SOURCE_ID, FIREHYDRANT_SOURCE_ID } from 'freshservice/constants/ticket';

// Configs & Classes
import ENV from 'freshservice/config/environment';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';

// Utils
import { openUrl, copyAttributesOfFormFields, isObjectEmpty } from 'freshservice/utils/common';
import populateValidations from 'freshservice/utils/populate-validations';
import { appendAutoCompleteQueryParams } from 'freshservice/utils/workspace';
import { focusOnErrorField, getErrorToasterMessage, parseFieldsRecursive } from 'freshservice/utils/form-field-utils/common';
import constructBusinessRuleErrorMessage from 'freshservice/utils/handle-business-rule-errors';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { processSectionFieldsValidation, resetSectionChildFields } from 'freshservice/utils/form-field-utils/section-fields';
import { processNestedFieldValidations } from 'freshservice/utils/form-field-utils/nested-field-validations';
import translatePaths from 'freshservice/utils/translate-path-value';
import { handleRequesterField } from 'freshservice/utils/modules/ticket/common';
import { filterAgentsByWorkspaceFuntion } from 'freshservice/utils/workspace';
import { scrollFieldToFocus } from 'freshservice/utils/common';

// Constants
import { PLANNED_EFFORT_REGEX, PLANNING_FIELDS, PLANNING_DATE_FIELDS } from 'freshservice/constants/workload';
import {
	GLOBAL_WORKSPACE_DISPLAY_ID,
	PRIMARY_WORKSPACE_DISPLAY_ID,
	WORKSPACE_STATES,
	WS_PREVIEW_SUPPORT_ARTICLE_LINK
} from 'freshservice/constants/workspace/common';
import {
	BUSINESS_RULES_URL,
	nonFormSchemaFields,
	customFieldNamePrefix,
	getBRSupportedModules
} from 'freshservice/constants/business-rule-executor';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { MAX_CC_EMAIL_COUNT, ENTITY_CLOSED_STATUSES, ENTITY_OPEN_STATUSES } from 'freshservice/constants/module-form';
import { URLS } from 'freshservice/constants/search';
import { RENDER_TYPES, SUBMIT_OPTIONS_HASH, MAJOR_INCIDENT_DEFAULT_SELECTED_OPTIONS } from 'freshservice/constants/tickets/new-ticket';
import { NEW_ENTITY_FORM_CALLBACK, CUSTOM_FIELDS_PREFIX } from 'freshservice/constants/common/form-callbacks/new-entity'
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { LOCATION_LOOKUP_API } from 'freshservice/constants/common/form-field-configs/default';
import { SR_TYPES, INCIDENT, TICKET_STATUS_KEY_BY_VALUE } from 'freshservice/constants/ticket';
import { MAJOR_INCIDENT } from 'freshservice/constants/app-constants';
import { MAX_ASSOCIATIONS } from 'freshservice/constants/app-components/associate-assets';
import { getChangeMatchingWindows } from 'freshservice/utils/modules/change/common';
import { LIFECYCLE_FOR_CHANGE_TYPE_URL } from 'freshservice/constants/lifecycle-handler';

// TODO: Make component generic, fix `ticket` usages everywhere in this component
const FROALA_EDITOR_UNIQUE_ID = 'new-form-froala-editor';

/**
 * class UiComponentsCommonModuleNewFormComponent
 * @public
 *
 * @description
 * Contains support for new ticket form render & attachments along with validations(default & closure)
 *
 * @param {Object} config - Module configuration
 * @param {String} [renderType=full-page] - RENDER_TYPES.fullPage (default) | RENDER_TYPES
 * @callback [cancelCallback] - Cancel btn callback when `renderType=RENDER_TYPES.sideModal | RENDER_TYPES.childTicketAssociationFlow`
 * @callback [saveCallback]	- Save btn callback when `renderType=RENDER_TYPES.sideModal | RENDER_TYPES.childTicketAssociationFlow`
 * 	- @param {Object} newTicket - newly created ticket object
 * @param {string} buttonsTargetId - Target element id to place the form cancel-submit btns via wormhole
 * @param {string} saveBtnText - To display the context information text
 */
export default class UiComponentsCommonModuleNewFormComponent extends Component {
	config = this.args.config;

	agentsList = A([]);
	requiredFieldsOnClose = A([]);

	// Ticket module specifics
	saveAndNew = false;
	ticketTemplate = null;

	fieldNameToHintComponentMap = {
		requester_id: 'ui-components/common-module/new-form/add-new-requester-link'
	};

	brExecutor;
	isBrNotExecutedOnFormLoad;
	froalaEditor;
	formSchemaHash = {};
	customMultiSelectNameIdMap = {};
	RENDER_TYPES = RENDER_TYPES;
	addNewRequesterLinkTranslationPath = ENV.APP.mspEnabled ? 'fs.tickets.add_new_contact_link' : 'fs.tickets.add_new_requester_link';
	DASHBOARD_ROUTE = 'dashboard.index';
	buttonsTargetId = this.args.buttonsTargetId || 'form-footer';
	hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.config.module);
	selectedWorkspaceInfo = null;
	isInitialFormLoad = true;

	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('entity-templates') entityTemplatesService;
	@service('locations') locationsService;
	@service marketplaceAdapter;
	@service marketplaceEventApi;
	@service('tickets') ticketsService;
	@service('changes') changesService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service workspaces;
	@service currentTheme;
	@service marketplaceAppsFilter;

	@storageFor('tickets/list/interface') ticketsCommonStorage;

	@tracked addedCcEmails = [];
	@tracked modelSchema = {};
	@tracked fieldActions = {};
	@tracked attachments = A([]);
	@tracked cloudFiles = A([]);
	@tracked sharedAttachments = A([]);
	@tracked associatedAssets = A([]);
	@tracked templateTask;
	@tracked maintenanceWindows = [];
	@tracked showTemplates = true;
	@tracked showCreateRequesterModal;
	@tracked selectedTemplate = null;
	@tracked isCopyingParentOnLoad = false;
	@tracked isCopyingParentTicket = false;
	@tracked renderAssociateAssetList = false;
	@tracked invalidSectionFields = null;
	@tracked brFieldStates = nonFormSchemaFields;
	@tracked mkpSubmitNewHidden;
	@tracked mkpSubmitCloseHidden;
	@tracked mkpSubmitResolveHidden;
	@tracked brSubmitCloseHidden;
	@tracked brSubmitResolveHidden;
	@tracked descMkpApps = [];
	@tracked isMkpPlaceholderRegistered = false;
	@tracked resetFormSchema = false;
	@tracked isCaptureParentTicketDetailsSelected = false;
	@tracked fireMatchingLifecycleFetch = true;
	@tracked moduleFieldsInitLoadInstance;
	@tracked wsFieldHidden = false;
	@tracked brHasNarrowedWorkspaces = false;
	@tracked initBusinessRulesPromise;

	@equal('config.module', 'release') isReleaseModule;
	@equal('config.module', 'change') isChangeModule;
	@equal('config.module', 'ticket') isTicketModule;

	/** Ticket and change new forms: Single Workspace Behavior*/
	get shouldApplySingleWorkspaceFieldBehavior() {
		return (this.isTicketModule || this.isChangeModule) && this.isMultiWorkspaceMode;
	}
	@reads('args.renderType') renderType = RENDER_TYPES.fullPage; // RENDER_TYPES
	@reads('args.parentTicket') parentTicket;
	isRelatedTicketModule = this.isTicketModule && this.config.uniqueId === 'related-tickets';

	selectedTemplateData = null;

	/*
	 interfaceFormProperties - Data from the marketplace app is set in mkpAdapter Service.
	 Once it is set, the hash is iterated to find the form field and the relevant operaation (visibility, accessibility) is performed.
	 We are using evented service and it is initialised in constructor
	*/
	dynamicFormSchema(options, actionName) {
		let data = this.marketplaceAdapter.interfaceFormProperties[this.args.page];
		let key;

		for (key in data) {
			let splitKey = key.split('-');
			let fieldName = splitKey[0];
			let propertyName = splitKey[1];
			let field = this.formSchemaHash[fieldName];
			// For hide/show and enable/disable entry, property in MarketplaceConstants.interfaceActions would be 'hidden'/'editable' respectively
			let isVisibilityOrAccessibilityEntry = ['hidden', 'editable'].includes(propertyName);

			if(field && isVisibilityOrAccessibilityEntry) {

				const isFieldAndPropertyMatchingWithMKPEventData =
					(propertyName === 'hidden' && ['show', 'hide'].includes(actionName))
					|| (propertyName === 'editable' && ['enable', 'disable'].includes(actionName)); // Used only for Change module

				if (!this.isChangeFullPage || (this.isChangeFullPage && fieldName === options.field && isFieldAndPropertyMatchingWithMKPEventData)) {
					const hasMatchedLifeCycleForChangeModule = this.isChangeFullPage && field.changeLifeCycleStatusField;
					const isKeyNameEditable = propertyName === 'editable';
					if (isKeyNameEditable && hasMatchedLifeCycleForChangeModule) break;

					set(field, propertyName, data[key]);

					if(field.isNestedField) {
						let leveltwo = field.fields[0];
						let levelThree= leveltwo.fields[0];
						set(leveltwo, propertyName, data[key]);
						set(levelThree, propertyName, data[key]);
					}

					if (this.isChangeFullPage) break; // If its a change module we are not updating all fields instead we are updating only the field that user has triggered the change. Hence exiting the loop once field is updated
				}
			}
		}

		if(options.field === 'addRequester') {
			let hideAddNewReqOpt = this.marketplaceAdapter.interfaceFormProperties[this.args.page]['addRequester-hidden'];
			if(hideAddNewReqOpt != undefined) {
				set(this.formSchemaHash['requester_id'], 'fieldOptions.creatable', !hideAddNewReqOpt);
			}
		}
	}

	/*
	interfaceFormProperties - Data from the marketplace app is set in mkpAdapter Service.
	Once it is set, the hash is iterated to find the form field and the set value opertation is performed.
	We are using evented service and it is initialised in constructor
	*/
	setMarketplaceValue(options) {
		if (this.isValidMKPField(options.field)) {

			let setValueForField = (fieldName, value) => {
				let lookupHash = this.formSchemaHash;

				if (this.isValidMKPField(fieldName)) {
					if (fieldName === 'requesterId') {
						value = { details: value };
					} else if (['plannedStartDate', 'plannedEndDate'].includes(fieldName)) {
						value = this.moment.moment(value);
					}
					if((fieldName in this.modelSchema) || (fieldName in lookupHash)) {
						this.formFieldUpdate(this.modelSchema, fieldName, value);
					}
				}
			};

			if (this.isChangeFullPage) {
				const {field, fieldValue} = options;
				setValueForField(field, fieldValue);
			} else {
				let data = this.marketplaceAdapter.interfaceFormProperties[this.args.page];
				let key;
				for (key in data) {
					let splitKey = key.split('-');
					// For setVale entry, property in MarketplaceConstants.interfaceActions would be 'value'
					let isSetValueEntry = splitKey[1] === 'value';

					if (isSetValueEntry) {
						let fieldName = splitKey[0];
						setValueForField(fieldName, data[key]);
					}
				}
			}
		}
	}

	modifySubmitOptions(actionName, value) {
		let optionType = SUBMIT_OPTIONS_HASH[value];
		if (optionType) {
			if (actionName === 'hide') {
				this[optionType] = true;
			} else if(actionName === 'show') {
				this[optionType] = false;
			}
		}
	}

	setOptionsHandler(field, values) {
		let expectedChoices = this.formSchemaHash[field].getChoices.filter(choice => values.includes(choice['id'].toString()));
		set(A(this.formSchema.fields).findBy('name', field), 'getChoices', expectedChoices);
	}

	isValidMKPField(field) {
		let formType = `new_${this.config.module}_property`;
		return MarketplaceConstants.ALLOWED_MKP_FIELDS[formType].includes(field) || field.startsWith(CUSTOM_FIELDS_PREFIX);
	}

	getSchemaLookupHash(){
		parseFieldsRecursive(this.formSchema.fields, (_field) => {
			this.formSchemaHash[_field.name] = _field;
		});
	}

	@action
	saveChangeFromMatchingWindows() {
		this.saveEntity.perform();
	}

	@computed('agentsGroupsService.isFinished', 'locationsService.isFinished', 'moduleFieldsInitLoadInstance.isRunning', 'fetchWorkspaceFormFields.isRunning')
	get isDataLoaded() {
		return !this.moduleFieldsInitLoadInstance?.isRunning && !this.fetchWorkspaceFormFields?.isRunning && this.agentsGroupsService.isFinished && this.locationsService.isFinished;
	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('moduleFieldsService.moduleFieldsUpdated')
	get maxEmailCC() {
		let count = this.moduleFieldsService[`${this.config.module}FormFieldsMeta`]?.max_email_count;
		return isPresent(count) ? (count - 1) : MAX_CC_EMAIL_COUNT;
	}

	get emailValidationConfig() {
		return { type: 'email', allowNonTld: true, extractFrom: 'details', minTldLength: 2, maxLength: 255 };
	}

	get isTypeFieldVisible() {
		return this.moduleFieldsService[`${this.config.module}FormFieldsMeta`]?.visible_type_field === 'true';
	}

	get agentCannotAddRequester() {
		return this.currentAccount.hasTempFeature('agent_cannot_add_requester');
	}

	get isRenderedAsSideModal() {
		return [RENDER_TYPES.sideModal, RENDER_TYPES.childTicketAssociationFlow].includes(this.renderType);
	}

	get shimmerComponentMode() {
		return this.args.renderFullWidthShimmer ? 'full' : null;
	}

	get hasValidations() {
		return !!this.modelSchema.validations;
	}

	get hasDepartmentSearchFeature() {
		return this.currentAccount.hasFeature('department_search');
	}

	get disableSubmit() {
		return this.formSubmit.isRunning || this.saveEntity.isRunning || this.attachments.isAny('taskInstance.isRunning');
	}

	get showTemplateParentContext() {
		return (this.args.config.enableTemplate !== undefined) ? this.args.config.enableTemplate : true;
	}

	get showTemplateBanner() {
		return this.entityTemplatesService.isTemplatesFeatureEnabled && this.showTemplates && this.showTemplateParentContext;
	}

	get showTemplateField(){
		return this.showTemplateBanner && (this.isDataLoaded || this.selectedWorkspace);
	}

	get isD42Enabled() {
		return this.currentAccount.isD42Enabled;
	}

	get isAssetsFeatureEnabled() {
		return this.currentAccount.isAssetManagementEnabled && this.currentUser.hasAbility('view_ci');
	}

	get isMajorIncidentModule() {
		return this.config.module === 'ticket' && this.config.subModule === 'Major Incident';
	}

	get showAssociateAssetBtn() {
		return this.isAssetsFeatureEnabled && !this.marketplaceAdapter.interfaceFormProperties[this.args.page]?.["associateAsset-hidden"];
	}

	get entityStatuses() {
		return ENTITY_CLOSED_STATUSES[this.config.module];
	}

	get formId() {
		return `new-${this.config.module}-form`;
	}

	get submitBtnModuleSpecificClass() {
		return `new-${this.config.module}-submit-btn`;
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	/**
	 * The fields from the parent that can be copied to the new form.
	 */
	get fieldsCopyFromParent() {
		return this.config?.fieldsCopyFromParent;
	}

	get isChangeFullPage() {
		return this.isChangeModule && this.args.page === 'newChange';
	}

	/**
	 * Whether parent fields can be copied without the user having to click the
	 * "Capture details from parent ticket" button.
	 */
	get copyFieldsFromParentOnLoad() {
		return this.config?.copyFieldsFromParentOnLoad;
	}

	/**
	 * Planning fields section present below attachment container in New change full page
	 * whereas in other forms, attachment container will be the last
	 */
	get hasContentBelowAttachments() {
		return this.isChangeFullPage;
	}

	/**
	 * Switching workspace dropdown to autocomplete flag
	 * This is enabled only in the new ticket creation page not in other places where this component used.
	 */
	get showWSAutocomplete() {
		return this.currentAccount.msp && this.config.module === 'ticket' && this.config.uniqueId === 'create-new-ticket';
	}

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

	// eslint-disable-next-line
	@computed('moduleFieldsService.moduleFieldsUpdated', 'resetFormSchema', 'agentsGroupsService.agentsGroupsUpdated')
	get formSchema() {

		let fields = this.moduleFieldsService[`${this.config.module}FormFields`];

		if (fields) {
			const options = {
				defaultFieldMap: this.config.fieldsMap,
				fieldConfig: this.config.fieldConfig,
				module: this.config.module,
				subType: this.config.uniqueId,
				filterWorkspaceChoices: this.config.filterWorkspaceChoices,
				workspacesToShow: this.config.workspacesToShow,
				locationLookupApiLink: `${this.fetch.host}${LOCATION_LOOKUP_API}`,
				workspaceId: this.selectedWorkspace,
				allowRenderLikeSIC: get(this.config, 'allowRenderLikeSIC'),
				subModule: this.config.subModule,
				excludedFields: this.isReleaseModule ? this.config.excludedFields : null // Setting this attribute only for release module as for other modules its handled from this.formFieldsCallback
			};
			let workspaceField = fields.findBy('name', 'workspace_id');
			if(this.showWSAutocomplete && workspaceField) {
				workspaceField.additionalParams = {
					state: 'active'
				};
				if(!this.currentAccount.hasTempFeature('msp_client_acl')) {
					workspaceField.additionalParams.privilege = this.config.privilegeName;
				}
				workspaceField.switchToAutocomplete = true;
			}
			// remove global workspace choice
			if (this.isMultiWorkspaceMode) {
				if(workspaceField){
					if (this.isTicketModule) {
						let allowedWorkspaceIds = [];

							allowedWorkspaceIds = this.workspaces.getCurrentUserWorkspaces(false).map(workspace => parseInt(workspace.id));
						workspaceField.choices = workspaceField.choices.filter(({ state, id }) => (
							(state === WORKSPACE_STATES.ACTIVE && id !== GLOBAL_WORKSPACE_DISPLAY_ID) || allowedWorkspaceIds.includes(id)
						))
					}
					else{
						let workspaceChoices = workspaceField.choices,
							choiceIndex = workspaceChoices?.findIndex(obj => obj.id === GLOBAL_WORKSPACE_DISPLAY_ID);

						(choiceIndex > -1) && workspaceChoices && workspaceChoices.splice(choiceIndex, 1);
					}
				}
			}

			// final schema after api call
			let schema = fieldsBuilder(
				fields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				this.agentsGroupsService,
				this.locationsService,
				NEW_ENTITY_FORM_CALLBACK.bind(null, options)
			);

			this._updateWorkspaceRefModel(schema, this.selectedWorkspaceInfo);

			// Create record must be called on or before formFieldsCallback is called
			if (isObjectEmpty(this.modelSchema)) {
				this.createRecord(schema);
			}

			this.formFieldsCallback(schema);
			schema.formOptions = {
				reApplyValidations: true,
				formId: this.formId,
				// pass false via config to get new inline search for single select dropdowns
				allowRenderLikeSIC: get(this.config, 'allowRenderLikeSIC')
			};

			run.next(() => {
				this.getSchemaLookupHash();
				this.customMultiSelectNameIdMap = this.marketplaceEventApi.prepareCustomMultiselectMap(this.formSchema.fields);
			});

			if (this.isChangeModule) {
				schema.fields.forEach((f) => {
					if (f.hint) {
						this.fieldNameToHintComponentMap[f.name] = "ui-components/form-fields/form-hint";
					}
				});
				this.fieldNameToHintComponentMap['change_window_id'] = this.config.maintenanceWindowHintComponent;
				this.changesService.handleMaintenanceWindowField(schema);
			}

			if(this.isRelatedTicketModule) {
				this.updatedFieldsForRelatedTickets(schema);
			}

			//TODO: major incident argument should be passed as an argument from parent component
			if(this.isMajorIncidentModule) {
				this.filterWorkspaceForMajorIncident(schema);
			}

			if(this.isTicketModule) this.updateEmailComponentFields(schema.fields);
			let wsField = schema.fields.find(field => field.name === 'workspace_id');
			if (this.shouldApplySingleWorkspaceFieldBehavior && wsField) {
				set(wsField, 'hidden', this.wsFieldHidden);
			}
			return schema;
		}
		// default case
		return { fields: [] };
	}

	updateEmailComponentFields(fields) {
		fields.forEach((field) => {
			if (['email-component', 'addCC'].includes(field.name)) {
				const requesterOrCCField = field.fields.find(
					(emailField) => ['requester_id', 'ccEmails'].includes(emailField.name)
				);
				if (requesterOrCCField) {
					requesterOrCCField.link = appendAutoCompleteQueryParams({
						basePath: requesterOrCCField.link,
						workspaceId: this.selectedWorkspace,
						currentAccount: this.currentAccount,
						baseCondition: this.selectedWorkspace
					});
				}
			}
		});
	}

	get froalaEditorElementById() {
		return `${this.config.uniqueId}-${FROALA_EDITOR_UNIQUE_ID}`;
	}

	get isCaptureParentDetailEnabled() {
		//	"Capture details from parent ticket" checkbox is shown if fieldsCopyFromParent is present but only when `copyFieldsFromParentOnLoad` is not enabled
		return (this.RENDER_TYPES.childTicketAssociationFlow === this.renderType) || (this.fieldsCopyFromParent?.length > 0 && !this.copyFieldsFromParentOnLoad);
	}

	get captureParentTicketDetailsLabel() {
		const module = (this.config.parentModule || this.config.module).toLowerCase();
		const prefix = this.args.isParentTicketFlow ? 'fs.form.capture_from_child_' : 'fs.form.capture_from_parent_';
		return `${prefix}${module}`;
	}

	get getWsInfo() {
		let infoConfig = { showWsInfo: false, wsInfoText: '' };
		if (this.ticketsCommonStorage.get('hideWsInfoTicket')) {
			return infoConfig;
		}
		let workspaceField = this.formSchema.fields.find(field => field.name === 'workspace_id') || {};
		if (this.isTicketModule && this.isMultiWorkspaceMode && !workspaceField.hidden) {
			let wsChoices = workspaceField.getChoices || [];
			let activeWsCount = wsChoices.filter(choice => choice.state === WORKSPACE_STATES.ACTIVE).length;
			if (wsChoices.length - activeWsCount > 0) {
				infoConfig.showWsInfo = true;
				let i18nString = activeWsCount == 1 ? 'fs.tickets.draft_ws_info_1' : 'fs.tickets.draft_ws_info_2';
				infoConfig.wsInfoText = this.intl.t(i18nString, { supportLink: WS_PREVIEW_SUPPORT_ARTICLE_LINK });
			}
		}
		return infoConfig;
	}

	constructor() {
		super(...arguments);

		this.initCtrlEnterService();

		if (this.isChangeModule) {
			this.changesService.migrateRecentTemplateToEmber();
			this.changesService.on('saveChangeFromMatchingWindows', this, this.saveChangeFromMatchingWindows);
			this.changesService.on('handleFormSubmitFailure', this, this.handleFormSubmitFailure);
		}
		// initialize fetch locations
		this.locationsService.fetch();

		// Need to set selected workspace in case of side modal flows, where we retain parent's workspaceId
		if(isPresent(this.config?.defaultSelectedOptions?.workspaceId)) {
			this.selectedWorkspace = this.config.defaultSelectedOptions.workspaceId;
		}

		this.initBusinessRulesPromise = this.hasBRSupport ? this.initBusinessRules() : Promise.resolve();

		this.validateParams();
		this.fetchDependenciesOnInit();

		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.interfaceValue, this, this.dynamicFormSchema);
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setSubmitBtnOptions, this, this.modifySubmitOptions);
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setOptions, this, this.setOptionsHandler);

		// scroll to top if already scrolled down.
		run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);

		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.config.module)}`);
	}

	filterWorkspaceForMajorIncident(schema) {
		const workspaceField = schema.fields?.find(field => field.name === 'workspace_id');
		const majorIncidentEnabledWorkspaces = this.currentAccount.majorIncidentEnabledWorkspaces;
		if(majorIncidentEnabledWorkspaces?.length && workspaceField?.getChoices) {
			workspaceField.getChoices = workspaceField.getChoices.filter(workspace => {
				return majorIncidentEnabledWorkspaces.includes(+workspace.id) && this.currentUser.hasAbility('mi_create', workspace.id);
			});
		}
	}

	validateParams() {
		// Assert mandatory params
		assert(
			'Module config data is required to render the new form',
			isPresent(this.args.config)
		);

		if (this.isRenderedAsSideModal) {
			assert(
				'Save callback is required to send the created ticket back to parent component',
				isPresent(this.args.saveCallback)
			);

			assert(
				'Cancel callback is required which can be used by parent component to perform actions like closing the modal',
				isPresent(this.args.cancelCallback)
			);
		}

		if (this.renderType === RENDER_TYPES.childTicketAssociationFlow) {
			assert(
				'Parent ticket is required to prefill values from parent ticket when copy button is selected',
				isPresent(this.parentTicket)
			);
		}
	}

	fetchDependenciesOnInit() {
		if (this.isMultiWorkspaceMode) {
			let fetchFieldsForWorkspace = this.selectedWorkspace ? +this.selectedWorkspace : GLOBAL_WORKSPACE_DISPLAY_ID;
			this.moduleFieldsInitLoadInstance = this.moduleFieldsService.fetchModuleFields.perform(this.config.module, null, fetchFieldsForWorkspace); // fetch global fields on form load
		}
		else{
			this.moduleFieldsInitLoadInstance = this.moduleFieldsService.fetchModuleFields.perform(this.config.module);
		}
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: '.new-entity-form-elements-container',
			submitBtnSelector: `.${this.submitBtnModuleSpecificClass}`
		});
	}

	// Ticket module specific
	insertCannedResponseContent(FroalaEditorExtendedComponent, selectedCannedResponse) {
		if (FroalaEditorExtendedComponent?.editor) {
			const froalaEditor = FroalaEditorExtendedComponent.editor;
			froalaEditor.html.insert(this.currentTheme.getThemedContent(selectedCannedResponse.contentHtml));

			/* model schema update */
			this.modelSchema['description'] = this.currentTheme.getLightThemeContent(froalaEditor.html.get());
			selectedCannedResponse.attachments.forEach((attachment) => {
				if (!this.sharedAttachments.includes(attachment)) {
					this.sharedAttachments.pushObject(attachment);
				}
			});

			froalaEditor.events.focus();
		}
	}

	/**
	 *
	 * error response is different for api calls happening via fetch request and entity model
	 * this method is used to construct error response required to show proper message in toaster
	 * @param {*} errorResponse  - response returned by api call
	 * @param {*} source - FETCH_SERVICE_CALL or MODEL_ACTION
	 * @returns updated error object
	 */
	prepareErrorHandlingData(errorResponse, source='MODEL_ACTION') {
		let errorObject = errorResponse?.errors ? errorResponse.errors[0] : {};
		if (source === 'FETCH_SERVICE_CALL') {
			let {code, field, message } = errorObject;
			errorObject.detail = {code, field, message};
			errorObject.title = errorResponse.description;
			['code', 'field', 'message'].forEach(item => delete errorObject[item]);
		}
		return errorObject;
	}

	@action
	handleFormSubmitFailure(errorResponse, source) {
		let errorObject = this.prepareErrorHandlingData(errorResponse, source);
		let { status, detail = {}, title } = errorObject;
		let { code, field, message } = detail; // {code, description, message}
		let errorMsg = null;

		this.flashMessages.clearMessages();
		let flashMessageOptions;

		if (code === 'violated_business_rules') {
			// BUSINESS RULE VIOLATION

			let formFieldHash = null; // Fields map to match error field name and show its label in toastr

			if (this.isChangeModule) {
				formFieldHash = this.moduleFieldsService[`${this.config.module}FormFieldHash`];

				/**
				 * Skipping the last param - `dynamicNFSFields` for the below BR msg construction
				 * as both maintenance window field & planning fields (default+custom) are already present in the formFieldHash
				 */
			}

			// 1. Construct error message
			errorMsg = constructBusinessRuleErrorMessage(detail, this.intl, formFieldHash);
			flashMessageOptions = { destroyOnClick: false, sticky: true };

			// 2. Analyse error key type for further actions
			let { description } = detail;
			let errorKey = Object.keys(description)[0];
			let errorValue = Object.values(description)[0];

			if (errorKey === 'field_is_disabled') {

				// 2.1 Reset value in UI for the disabled field, in case of failure.
				this.setDefaultValue(errorValue, this.formSchema);
			}

		} else if (code === 'violated_closure_rules') {
			// CLOSURE RULE VIOLATION

			let statusField = A(this.formSchema.fields).findBy('name', 'status');
			let openStatusId = ENTITY_OPEN_STATUSES[this.config.module];
			let openStatusChoice = A(statusField.getChoices).findBy('id', openStatusId);
			let pendingStatusChoice = A(statusField.getChoices).findBy('id', '3');

			let openStatusLabel = openStatusChoice?.value || this.intl.t('fs.common.open');

			if (this.renderType === RENDER_TYPES.childTicketAssociationFlow) {
				errorMsg = this.intl.t('fs.tickets.errors.closure_rules_generic_error_child_ticket', {
					statusLabel: statusField.label,
					openStatusLabel: openStatusLabel,
					pendingStatusLabel: pendingStatusChoice?.value || this.intl.t('fs.common.pending')
				});
			} else {
				errorMsg = this.intl.t('fs.tickets.errors.closure_rules_generic_error', {
					module: this.intl.moduleName(this.config.module),
					statusLabel: statusField.label,
					openStatusLabel: openStatusLabel
				});
			}
			flashMessageOptions = {destroyOnClick: false, sticky: true};

		} else if (status === HTTP_STATUS_CODES.Forbidden.toString()) {
			// FORBIDDEN
			errorMsg = this.intl.t('fs.tickets.errors.invalid_privilege');

		} else if(['blocked_user_cannot_create_ticket', 'user_email_not_belongs_to_client', 'domain_mapped_to_another_client'].includes(code)) {
			// Blocked user cannot create ticket
			// user_email_not_belongs_to_client - when an email belonging to a different client is used to create a ticket.
			// domain_mapped_to_another_client - when an domain mapped to a different client is used to create a ticket.
			errorMsg = message;
			flashMessageOptions = {
				destroyOnClick: false,
				sticky: true,
				htmlSafe: true
			};
		} else if (isPresent(errorObject) && title && field) {
			// FIELD SPECIFIC ERROR
			let formFieldHash = this.moduleFieldsService[`${this.config.module}FormFieldHash`];

			// combination of different email fields
			let emailFieldsMap = {
					email: formFieldHash['requester'].label,
					requester_id: formFieldHash['requester'].label,
					requested_for_email: this.intl.t('fs.form.requested_for'),
					requested_for_id: this.intl.t('fs.form.requested_for'),
					cc_emails: this.intl.t('fs.form.cc_label')
			}

			let getFieldName = (fieldName) => {
				if(fieldName in emailFieldsMap){
					return emailFieldsMap[fieldName];
				} else if((fieldName in formFieldHash) || (`cf_${fieldName}` in formFieldHash)){
					return formFieldHash[`cf_${fieldName}`]? formFieldHash[`cf_${fieldName}`].label : formFieldHash[fieldName].label;
				} else {
					return capitalize(fieldName.split('_').join(' '));
				}
			}

			errorMsg = getErrorToasterMessage(errorResponse.errors, getFieldName, this.intl);

			if(errorResponse.errors.length > 1){
				flashMessageOptions = {
					destroyOnClick: false,
					sticky: true,
					htmlSafe: true
				};
			} else {
				flashMessageOptions = {
					destroyOnClick: false,
					sticky: true
				};
			}
		} else {
			// OTHERS
			errorMsg = this.intl.t('fs.errors.something_went_wrong');
		}

		this.flashMessages.danger(errorMsg, flashMessageOptions);
		run.next(() => document.querySelector(`.${this.submitBtnModuleSpecificClass}`)?.focus());
		this.args?.onErrorCallback?.();
	}

	createRecord(schema) {
		if (this.isMultiWorkspaceMode) {
			this.selectedWorkspace = this.modelSchema.workspaceId || this.config.defaultSelectedOptions['workspaceId'];
		}

		this.modelSchema = this.store.createRecord(
			this.config.module
		)

		this.setDefaultValues(schema);
	}

	/*
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
	*/
	// eslint-disable-next-line
	updatedFieldsForRelatedTickets(schema) {
		return null;
	}

	// Set default value for a given field name from the given formSchema
	setDefaultValue(fieldName, schema) {
		let field = schema.fields.find((f) => f.name === decamelize(fieldName));

		if (field) {
			let { defaultField, inputType, optionValuePath } = field;

			if (defaultField) {
				let isDropdown = inputType === 'power-select-field';

				if (isDropdown) {
					// For dropdown fields set first choice as default values
					let hasPlaceholder = this.isChangeModule && field.allowNull && field.allowNullLabel;
					if(field.getChoices.length && !hasPlaceholder) this.modelSchema.set(fieldName, field.getChoices[0][optionValuePath]);
				} else {
					// For other types of fields, set it from configuration
					this.modelSchema.set(fieldName, this.config.defaultSelectedOptions[fieldName]);
				}
			}
		}
	}

	// Never use this.formSchema if 'schema' parameter is passed to the method as this method is called from 'get formSchema' method it will lead to infinite loop
	async setDefaultValues(schema) {
		if (this.isDataLoaded) {
			schema = schema || this.formSchema;
			let fieldsNames = Object.keys(this.config.defaultSelectedOptions);

			// skip setDefaultValue for workspaceField instead directly set here
			if(this.isMultiWorkspaceMode) {
				fieldsNames = fieldsNames.filter(fieldName => (fieldName !== 'workspaceId'));

				let wsValue = this.config?.defaultSelectedOptions?.workspaceId;
				(wsValue && this.modelSchema.set('workspaceId', wsValue))
			}

			fieldsNames.forEach(fieldName => this.setDefaultValue(fieldName, schema));

			if(this.config.module === 'ticket') {
				// By default set to Incident type
				if (this.isTypeFieldVisible) this.modelSchema.type = 'Incident';
				if (this.isMajorIncidentModule) {
					this.modelSchema.type = MAJOR_INCIDENT;
					Object.keys(MAJOR_INCIDENT_DEFAULT_SELECTED_OPTIONS).forEach(field => {
							set(this.modelSchema, field, MAJOR_INCIDENT_DEFAULT_SELECTED_OPTIONS[field]);
					});
				}
			}

			run.next(async () => {
				//	Setting isCopying as true if `this.copyFieldsFromParentOnLoad`. It will be set as false after copy is complete.
				this.isCopyingParentOnLoad = this.copyFieldsFromParentOnLoad;
				if ((this.config.module === 'change' || this.config.module === 'problem' || this.config.module === 'release') && this.parentTicket) {
					if(this.isD42Enabled) {
						this.modelSchema.associatedCisAndServicesIds = await this.captureD42AssetDetails();
					} else if(this.isAssetsFeatureEnabled) {
						this.associatedAssets = await this.captureAssetDetails();
					}
				}

				if (this.copyFieldsFromParentOnLoad) {
					await this.captureParentTicketDetails(null, true);
					this.isCopyingParentOnLoad = false;
				}
			});

		}
	}

	/*
		In case of parent's workspace value not copyable, we overwrite it with first option of the workspacechoices here,
		Used in case of child sr, create from form flow
	*/
	checkAndOverwriteWorkspaceId(schemaFields, modelObject) {
		if (this.isMultiWorkspaceMode && modelObject) {
			let workspaceFieldChoices = A(schemaFields).findBy('name', 'workspace_id')?.getChoices;
			let formHasWsOption = workspaceFieldChoices && A(workspaceFieldChoices).findBy('id', modelObject.workspaceId?.toString());

			if(!formHasWsOption) {
				let updatedWsID = workspaceFieldChoices?.[0]?.id;
				modelObject.set('workspaceId', updatedWsID);
			}
		}
	}

	setRequiredForClosureFields() {
		const setClosureReqdValueCallback = (_field) => {
			if (_field.requiredForClosure) {
				if (this.isChangeModule) {

					let requiredStateByBr = this.brExecutor?._fieldStates[_field.name]?.required;
					// required config set by BR has higher precedence than form field config
					if(_field.editable && !isPresent(requiredStateByBr)) {

						/* BR does not create derived state for child nested fields.
							 Therefore, when handling nested fields, parent and child fields will be handled together.
							 The "isNestedField" flag is sent from the fieldsBuilder to identify the parent field.
						*/
						run.later(() => {
							// Double-check that the status hasn't changed in the meantime due to CLC
							const isEntityStatusClosed = Object.keys(this.entityStatuses).some((key) => this.entityStatuses[key] === +this.modelSchema['status']);
							if (!isEntityStatusClosed) return;
							if(_field.isNested) {
								// skip child fields and allow only parent nested field
								if(_field.isNestedField) {
									set(_field, 'required', _field.requiredForClosure);
									parseFieldsRecursive(_field.fields, (_field) => set(_field, 'required', _field.requiredForClosure));
								}
							} else {
								set(_field, 'required', _field.requiredForClosure);
							}
						}, 400);
					}
				} else {
					set(_field, 'required', _field.requiredForClosure);
				}
			}
		};
		parseFieldsRecursive(this.formSchema.fields, setClosureReqdValueCallback);
	}

	// Ticket module specific
	submitBtnsClickHandler(dropdown) {
		document.querySelector(`.${this.submitBtnModuleSpecificClass}`).click();
		dropdown.actions.close();
	}

	formReset() {
		// TODO: Have to handle Associate assets, Canned Response, other attachments reset when we start working on it.
		document.getElementById('hide-cc-btn')?.click();
		this.attachments = A([]);
		this.cloudFiles = A([]);
		this.sharedAttachments = A([]);
		this.associatedAssets = A([]);
		this.brHasNarrowedWorkspaces = false;
		this.args.solutionArticleSuggestionsCallback?.({}, '');
	}

	resetFroala() {
		if (this.froalaEditor) {
			this.froalaEditor.html.set(null);
			this.froalaEditor.undo.reset();
			this.froalaEditor.undo.saveStep();
		}
	}

	fireFormSchemaReset() {
		this.resetFormSchema = !this.resetFormSchema;
	}

	handleSubmitAndNew(newEntity) {
		this.fireFormSchemaReset();
		this.showTemplates = false;
		this.templateTask = null;
		this.selectedTemplate = null;
		this.addedCcEmails = [];
		run.later(() => {
			this.showTemplates = true;
		}, 0);
		this.resetFroala(); // Reset of froala editor is needed as froala editor plugin internally caches old value which will prevent emitting update event if the same value is set in description field after submit and new
		this.createRecord();
		newEntity.unloadRecord(); // unload newly created ticket model, if user selects submit and new option.
		this.formReset();
		this.modelSchema.set('tags', undefined); // Since from model, we are setting default value to empty Array addon is not detecting the change and not clering the previous value. so setting to undefined using set so that addon will detect the change
		this.updateDefaultWsField();
	}

	filterAttachments() {
		if (this.cloudFiles?.length) {
			this.modelSchema.set(
				'cloudAttachments',
				this.cloudFiles.map((cloudFile) => ({
					attachment_url: cloudFile.attachmentUrl,
					name: cloudFile.name,
					provider: cloudFile.provider
				}))
			);
		}

		const validAttachments = this.attachments
			.filter((file) => !file.limitError && file.id)
			.map((file) => this.store.peekRecord('attachment', file.id));

		this.modelSchema.set('attachments', validAttachments);
		this.modelSchema.set(
			'sharedAttachmentIds',
			this.sharedAttachments.filter((attachment) => !attachment.limitError)?.map((attachment) => +attachment.id)
		);
	}

	pushToMarketplace(property, value, oldValue){
		let eventName = property.startsWith(CUSTOM_FIELDS_PREFIX) ? MarketplaceConstants.CUSTOM_FIELDS_EVENT_NAME : property;
		let eventData = this.marketplaceEventApi.prepareEventData( property, value, oldValue, this.formSchemaHash, this.customMultiSelectNameIdMap);

		if(property == 'requesterId'){
			eventName = property;
			eventData = this.marketplaceEventApi.marketplaceData(oldValue?.email || oldValue?.details || '', value?.email || value?.details || ''); // for requesterEmailFilled event we do not need to extract email id
			this.marketplaceAdapter.publishEvent({type: MarketplaceConstants.eventMap[this.args.page]['requester'], data: eventData});
			eventData = this.marketplaceEventApi.marketplaceData(this.getRequesterEmailId(oldValue), this.getRequesterEmailId(value)); // for requesterChanged event we need to extract email id
		}

		if(eventName in MarketplaceConstants.eventMap[this.args.page]){
			this.marketplaceAdapter.publishEvent({type: MarketplaceConstants.eventMap[this.args.page][eventName], data: eventData});
		}
	}
// This method extracts email id from details field. in details field it appears as 'john doe <john.doe@domain.com>'. marketplace event app should return john.doe@domain.com
	getRequesterEmailId(requester){
		let emailInfo = requester?.email || requester?.details || '';
		let extractedValue = emailInfo?.match('<(.*)>');
		return isEmpty(extractedValue) ? '' : extractedValue[1];
	}

	setDepartmentField(departmentHash, model = this.modelSchema) {
		let departmentValue;
		if(isEmpty(departmentHash)) {
			departmentValue = undefined;
		} else {
			if (this.hasDepartmentSearchFeature) {
				departmentValue = {
					id: departmentHash.id,
					value: departmentHash.name
				};
			} else {
				departmentValue = departmentHash.id;
			}
		}
		this.formFieldUpdate(model, 'departmentId', departmentValue);
	}

	getNestedFieldsName(customFieldNames, field) {
		const getName = ((name) => name?.split(CUSTOM_FIELDS_PREFIX)[1]);
		// nested level 1
		customFieldNames.push(getName(field.name));

		if(field.fields?.length) { // nested level 2
			customFieldNames.push(getName(field.fields[0].name));

			if(field.fields[0].fields?.length) { // nested level 3
				customFieldNames.push(getName(field.fields[0].fields[0].name));
			}
		}
	}

	// TODO: Move this push logic to populate validations,
	// and send the form specific validations as third argument for populate validations
	checkAndPushAdditionalValidationsForField(validationsJSON, fieldName, additionalValidations) {
		let fieldValidation = validationsJSON[fieldName];
		if(fieldValidation) {
			!Array.isArray(fieldValidation) && (fieldValidation = [fieldValidation]);

			!Array.isArray(additionalValidations) && (additionalValidations = [additionalValidations])
			fieldValidation.push(...additionalValidations);

			validationsJSON[fieldName] = fieldValidation;
		} else {
			validationsJSON[fieldName] = additionalValidations;
		}
	}

	applyValidations() {
		let validationsJSON = populateValidations(this.formSchema.fields.filter(field => field.name != 'addCC'), {
			camelize: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
			disableCamelizeForCustomFields: true,
			validationOptions: {
				numberField: {
					gte: -9223372036854775808,
					lte: 9223372036854775807,
					integer: true
				}
			}
		});

		this.checkAndPushAdditionalValidationsForField(validationsJSON, 'requesterId', validator('custom-email', this.emailValidationConfig));

		if (this.isTicketModule) {
			// Unset all child fields of all parent section fields, those do not belong to the selected value
			// Set validations only for visible section fields, unset for others
			let { validationsJson } = processSectionFieldsValidation(
				validationsJSON,
				this.modelSchema,
				this.moduleFieldsService.ticketFormFields
			);

			validationsJSON = validationsJson;

			if(this.addedCcEmails.length) {
				this.checkAndPushAdditionalValidationsForField(validationsJSON, 'ccEmails', [
					validator('custom-email', { ...this.emailValidationConfig, multiple: true }),
					validator('custom-array-length-validator', { attributeName: 'ccEmails', maxLength: this.maxEmailCC })
				]);
			}

			// need to check if this is needed here
			if(SR_TYPES.includes(this.modelSchema?.type)) {
				this.checkAndPushAdditionalValidationsForField(validationsJSON, 'requestedForId', validator('custom-email', this.emailValidationConfig));
			}

			this.checkAndPushAdditionalValidationsForField(validationsJSON, 'tags', validator('custom-array-length-validator', { attributeName: 'tags', eleMinLength: 1, eleMaxLength: 50 }));
		}

		let dateFields = this.formSchema.fields.filter(field => PLANNING_DATE_FIELDS.includes(field.name))
		if((this.isChangeModule || this.isReleaseModule) && dateFields.length == 2){
			if (isPresent(this.modelSchema.plannedEndDate)){
				validationsJSON['plannedStartDate'] = [
					validator('presence', {
						messageKey: 'fs.validation.start_date_required',
						presence: true
					})
				]
			}
		}
		// TODO: Need to refactor the code
		if (this.isChangeModule || this.isReleaseModule || this.currentAccount.hasFeature('workload_management')) {
			let planningFields = this.formSchema.fields.filter(field => PLANNING_FIELDS.includes(field.name));
			planningFields.forEach((field) => {
				let fieldName = camelize(field.name);
				let dateValuesFilled = isPresent(this.modelSchema.plannedStartDate) && isPresent(this.modelSchema.plannedEndDate);

				if (['plannedStartDate', 'plannedEndDate'].includes(fieldName) && dateValuesFilled) {
					validationsJSON[fieldName] = [
						validator('date-time-validator'),
						validator('presence', {
							messageKey: 'fs.validation.required',
							presence: true
						})
					];

					let dateOnorBefore;
					if (isEqual(fieldName, 'plannedStartDate')) {
						dateOnorBefore = validator('iso-date', {
							before: this.modelSchema.plannedEndDate,
							precision: 'time'
						})
					} else if (isEqual(fieldName, 'plannedEndDate')) {
						dateOnorBefore = validator('iso-date', {
							after: this.modelSchema.plannedStartDate,
							precision: 'time'
						})
					}

					validationsJSON[fieldName].push(dateOnorBefore);
				}

				if (fieldName === 'plannedEffort') {
					if (isPresent(validationsJSON[fieldName])) {
						validationsJSON[fieldName] = [validationsJSON[fieldName]];
					} else {
						validationsJSON[fieldName] = [];
					}

					validationsJSON[fieldName].push(validator('format', {
						regex: PLANNED_EFFORT_REGEX,
						messageKey: 'fs.common.invalid_effort_format',
						allowBlank: true,
					}))
					validationsJSON[fieldName] = validationsJSON[fieldName].flat();
				}
			});
		}

		if (this.config.module === 'problem') {
			this.formSchema.fields.forEach((field) => {
				let fieldName = camelize(field.name);
				if ((fieldName === 'dueBy') && isPresent(this.modelSchema.dueBy)) {
					validationsJSON['dueBy'] = [
						validator('iso-date', {
							after: 'now',
							precision: 'time'
						})
					]
				}
			});
		}

		validationsJSON = processNestedFieldValidations(validationsJSON, this.modelSchema, this.formSchema.fields, {
			camelize: true,
			disableCamelizeForCustomFields: true
		});

		let Validations = buildValidations(validationsJSON);
		this.modelSchema.reopen(Validations);

		this.notifyValidationsChange();
	}

	onStatusUpdated(value, isValueChanged) {
		const closedStatuses = ENTITY_CLOSED_STATUSES[this.config.module];
		const isEntityStatusClosed = Object.keys(closedStatuses).some(
			(key) => closedStatuses[key] === +value
		);

		if (isEntityStatusClosed) {
			// Handling validations on `Resolve` or `Close`
			this.setRequiredForClosureFields();
			this.hasValidations && this.applyValidations();
		} else {

			// recursive resetting of `required` value for the fields with `requiredForClosure` set
			const resetFieldReqdValueCallback = (_field) => {
				let canReset = this.requiredFieldsOnClose.includes(_field.name) && _field.required;
				if(canReset) {
					const fieldStateInBR = this.brExecutor?._fieldStates?.[_field.name];
					if(fieldStateInBR) {
						const requiredStateModifiedByBR = fieldStateInBR?.requiredStateModifiedByBR; //Required state could be populated by BR rules or initial state of the form(ex: required on closure/submit) || This is either `true` or `undefined`.
						const isRequired = fieldStateInBR?.required;
						if (requiredStateModifiedByBR) {
								canReset = canReset && !isRequired;
						}
					}
					canReset && set(_field, 'required', false);
				}
			};

			parseFieldsRecursive(
				this.formSchema.fields,
				resetFieldReqdValueCallback
			);

			this.hasValidations && this.applyValidations();
		}

		if (isValueChanged) {
			// re-triggering business rules on status change to apply requiredForClose validations on BR
			/* BR rules are executed for a case where field was marked as not required by a br rule
					but it will be marked as required if "setRequiredForClosureFields" is run when "Save & Close" is clicked
					So "executeBusinessRules" is run once after running "setRequiredForClosureFields" to
					generate the final "optional" array which will be encoded in the JWT token to be skipped at API level
			*/
			this.executeBusinessRules(null, true);
		}
	}

	/*
        This method has been overridden in MSP mode,
        Ensure any further changes are updated in the overridden component class inside the msp folder.
	*/
	onWorkspaceUpdated(model, value, isValueChanged) {
		if(!isValueChanged) return;
		// fetch selected workspace related form fields

		this.args.onWorkspaceChange?.(this.currentAccount.mode === "itsm"? value : value?.id);

		const wsField = this.formSchema.fields?.find(field => field.name === 'workspace_id');
		if(wsField?.switchToAutocomplete) {
			this.selectedWorkspace = +value.id;
			set(model, 'workspaceId', this.selectedWorkspace);
			set(this, 'selectedWorkspaceInfo', value);
		} else {
			this.selectedWorkspace = +value;
		}

		this.brExecutor = null;
		this.onWorkspaceUpdatedCallback(model);
		this.moduleFieldsLoadInstance = this.fetchWorkspaceFormFields.perform(this.selectedWorkspace || GLOBAL_WORKSPACE_DISPLAY_ID);

		// If workspace is updated manually after clearing template (clearing template will nullify workspace),
		// need to set fireMatchingLifecycleFetch to true to enable api trigger for CLC in formFieldsCallback
		this.fireMatchingLifecycleFetch = true;

		if (this.hasBRSupport) {
			this.initBusinessRules(this.selectedWorkspace);
		}
	}

	onWorkspaceUpdatedCallback(model) {
		set(model, 'groupId', null); // clear group, as it is not common to other workspaces
	}

	@(task(function* (value) {
		yield this.moduleFieldsService.fetchModuleFields.perform(this.config.module, null, value);
	}).restartable())
	fetchWorkspaceFormFields;

	// Ticket module specific
	@(task(function* (subjectText) {
		yield timeout(500);

		let url = this.intl.formatMessage(URLS.SOLUTION_ARTICLES_SEARCH, {
			searchTerm: subjectText
		});
		if (this.selectedWorkspace) {
			url = `${url}&workspace_id=${this.selectedWorkspace}`;
		}

		const headers = { Accept: 'application/json; charset=utf-8' };

		return yield this.fetch
			.request(url, { headers }, true)
			.then(res => res.json());
	}).restartable())
	fetchSolutionArticleSuggestions;

	@(task(function* (value) {
		if (this.isTicketModule) {
			let result = [];
			if (value) {
				result = yield this.fetchSolutionArticleSuggestions.perform(value);
			}
			this.args.solutionArticleSuggestionsCallback?.(result, value);
		}
	})) subjectUpdateTask;

	@(task(function* (requesterId) {
		const url = `/itil/departments/user_departments?id=${requesterId}`;

		yield this.fetch
			.request(url, {}, true)
			.then((res) => res.json())
			.then((departments) => {
				// set empty department if the first option doesn't contain an id which means the requester doesn't belong to any department
				let department = isPresent(departments) && isPresent(departments[0]?.id) ? departments[0] : undefined;
				this.setDepartmentField(department);
			});
	}).restartable())
	updateDepartment;

	@(task(function* formSubmit(modelSchema) {
		this.saveAndNew = false;

		//It trigger the event which helps us to wrap editor content
		let froalaElemId = document.getElementById(this.froalaEditorElementById);
		if (froalaElemId) sendEvent(froalaElemId, 'wrapFont');

		this.removeInvalidCustomFieldAttrs(modelSchema);
		this.args?.onBeforeSaveCallback?.(modelSchema);

		// This will make customFields attribute to be present in changedAttributes which is used inside serialize() method of ember, If we use fragments then we dont need have this
		set(modelSchema, 'customFields', modelSchema.customFields);

		// Set workspace ID to modelSchema if workspace field is hidden
		if (this.shouldApplySingleWorkspaceFieldBehavior && this.wsFieldHidden) {
			set(modelSchema, 'workspaceId', this.selectedWorkspace);
		}

		this.filterAttachments();

		this.applyValidations();

		let { validations } = yield modelSchema.validate();

		if (!this.isD42Enabled) {
			if (isPresent(this.associatedAssets)) {
				modelSchema.assets = this.associatedAssets.map((asset) => ({'display_id': parseInt(asset.display_id || asset.id)}));
			} else {
				modelSchema.set('assets', undefined);
			}
		} else {
			// For D42, set flat fields directly on modelSchema before serialization
			// This matches the pattern used for non-D42 assets above
			this.mapD42EntityIdsForRequest(modelSchema);
		}

		// Non model schema fields ?
		const areNonModelSchemaFieldsValid = (!this.brExecutor || this.brExecutor.areNonModelSchemaFieldsValid(modelSchema));

		// Dynamic non model schema fields ?
		let areDynamicNonModelSchemaFieldsValid = true;

		if(this.isChangeModule) {
			areDynamicNonModelSchemaFieldsValid = this.moduleService.dynamicNFSFields.areDynamicNFSFieldsValid(modelSchema);
		}

		if (modelSchema.hasDirtyAttributes && validations.isValid && areNonModelSchemaFieldsValid && areDynamicNonModelSchemaFieldsValid) {
			// has BR Exceptions
			if (this.brExecutor?.executeValidationRules(modelSchema)) {
				modelSchema.hasErrors = true;
				return false;
			}

			// set BR field states
			this.brExecutor?.setFieldStates(modelSchema);

			modelSchema.hasErrors = false;

			if (this.renderType === RENDER_TYPES.childTicketAssociationFlow) {
				// For parent ticket flow, create parent ticket and associate current ticket as child
				// For child ticket flow, create child ticket and associate to current ticket as parent
				const createTicketPromise = this.args.isParentTicketFlow ? this.parentTicket.createParentTicket(modelSchema.serialize()) : this.parentTicket.createChildTicket(modelSchema.serialize());
				yield createTicketPromise
					.then((newTicket) => {
						this.flashMessages.clearMessages();
						this.args.saveCallback(newTicket);
						// we need to remove empty ticket record from store, otherwise it wont be be garbage collected as we are not saving the model schema
						this.modelSchema.rollbackAttributes();
						if (this.selectedTemplate) {
							const moduleTemplate = `${this.config.module}-template`;
							this.entityTemplatesService.addToRecentTemplates(moduleTemplate, this.selectedTemplate);
						}
					})
					.catch((errorResponse) => {
						this.handleFormSubmitFailure(errorResponse);
					});
			} else {
				if (this.isChangeModule) {
					// If change type is non mandated in field manager, null value can be set to it.
					//  To avoid that, form update is restricted till change type is filled
					if (!modelSchema.changeType) {
						this.flashMessages.danger(this.intl.t('fs.changes.errors.change_type_empty_for_create'));
						let changeTypeFieldEle = document.querySelector('[formserv-field-name="changeType"]');
						changeTypeFieldEle && scrollFieldToFocus(changeTypeFieldEle);
						return false;
					}
					// Blackout window/ maintenance window/ asset collision warning for new change creation
					yield this.args?.handleMatchingWindows?.(modelSchema, this.associatedAssets, this.formSchema);

				} else {
					yield this.saveEntity.perform(modelSchema);
				}
			}
		} else {
			modelSchema.hasErrors = true;
			// if cc email field is hidden
			if(this.addedCcEmails.length && validations.errors.find(error => error.attribute === 'ccEmails')) {
				run.next(() => document.querySelector('#add-cc-btn')?.click());
			}

			run.later(() => {
				const formContainer = document.querySelector('.new-entity-form-elements-container');
				const targetSelectors = this.isChangeModule ? 'input, button, [tabindex="0"]' : 'input, [tabindex="0"]'; // 'button' = planning field default states

				formContainer && focusOnErrorField(formContainer, targetSelectors);
			});
		}
	}).drop())
	formSubmit;

	mapD42EntityIdsForRequest(modelSchema) {
		if (modelSchema.associatedCisAndServicesIds) {
			const idsOnly = extractIdsFromAssociatedCisAndServicesIds(modelSchema.associatedCisAndServicesIds);
			const toIntArray = (arr) => (arr || []).map(Number).filter(n => Number.isInteger(n) && n);

			modelSchema.set('deviceIds', toIntArray(idsOnly.devices));
			modelSchema.set('assetIds', toIntArray(idsOnly.assets));
			modelSchema.set('resourceIds', toIntArray(idsOnly.resources));
			modelSchema.set('businessappIds', toIntArray(idsOnly.services));
		} else {
			modelSchema.set('deviceIds', undefined);
			modelSchema.set('assetIds', undefined);
			modelSchema.set('resourceIds', undefined);
			modelSchema.set('businessappIds', undefined);
		}

		return modelSchema;
	}

	@(task(function* saveEntity(modelSchema) {
		modelSchema = modelSchema || this.modelSchema;
		// Regular entity creation
		if (this.args.ticketIds) {
			set(modelSchema, 'ticketIds', this.args.ticketIds);
		}

		if(this.isD42Enabled) {
			modelSchema = this.mapD42EntityIdsForRequest(modelSchema);
		}

		yield modelSchema.save()
		.then((newEntity) => {
			// to prevent validations from re-triggering again as we modify data in the serializer (email fields) and
			// once the record is created and pushed to the store validations kick in and throws error
			this.createRecord();

			// Update recent ticket template cache only when successfully created the entity (ticket, change)
			if (this.selectedTemplate) {
				const moduleTemplate = `${this.config.module}-template`;
				this.entityTemplatesService.addToRecentTemplates(moduleTemplate, this.selectedTemplate);
			}

			if (this.isRenderedAsSideModal) {
				// parent component will receive newly created ticket & act accordingly.
				this.args?.saveCallback?.(newEntity);
			} else {
				this.flashMessages.clearMessages();
				if (this.isMajorIncidentModule) {
					this.flashMessages.success(this.intl.t('fs.tickets.ticket_success_message_for_mim'));
				} else {
					this.flashMessages.success(this.intl.t(`fs.create_success_message.${this.config.module}`));
				}

				if (this.saveAndNew) { 	// Submit and new
					this.handleSubmitAndNew(newEntity);
				} else {

					if (this.config.userHasViewPrivilege) {
						// Submit | Submit and close | Submit and resolve
						if(this.config.hasEmberShowEnabled){
							this.router.transitionTo(this.config.detailsView, newEntity.id);
						} else {
							openUrl(this.config.detailsView, newEntity.id);
						}
					} else {
						this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
						this.router.transitionTo(this.DASHBOARD_ROUTE);
					}

				}
			}
		})
		.catch((errorResponse) => {
			this.handleFormSubmitFailure(errorResponse);
		});
	}).drop())
	saveEntity;

	@action
	notifyValidationsChange() {
		set(this.formSchema.formOptions, 'reApplyValidations', !this.formSchema.formOptions.reApplyValidations);
	}

	// Ticket module specific
	@action
	updateStatusAndSubmit(dd, status) {
		this.formFieldUpdate(this.modelSchema, 'status', status);
		run.next(() => this.submitBtnsClickHandler(dd))
	}

	// Ticket module specific
	@action
	submitAndNew(dd) {
		this.submitBtnsClickHandler(dd);
		run.next(() => {
			this.saveAndNew = true;
		});
	}

	retriggerChangeLifecycle(formSchema, changeType, templateData) {
		if (this.isChangeModule) {
			let statusField = formSchema.fields.find((f) => f.name === 'status');
			run.next(() => {
				if (statusField) this.changeMatchingLifeCycle(formSchema, this.modelSchema, changeType || this.modelSchema.changeType, templateData);
				this.executeChangeMatchingWindow(formSchema);
			})

		}
	}

	// TODO: Move module specific code to utils or parent component dependding on the usage
	@action
	formFieldsCallback(formSchema) {
		// 1. Filter out excluded fields from the schema
		if (this.config.excludedFields) {
			let typeSectionFields = [], typeSectionFieldIndex = -1;
			formSchema.fields = formSchema.fields.filter(
				(field, index) => {
					if (field.name === 'type' && this.isTicketModule) {
						if (this.isMajorIncidentModule) {
							typeSectionFields = field?.fields || []; // extracting the fields(sections/subfields) of type field.
							if(field.fields?.length) {
								field.fields = []; // Removing the type section fields from the form to avoid duplication.
							}
							typeSectionFieldIndex = index;
						}
						if (this.isRenderedAsSideModal) field.editable = false; // In child ticket flow type will be always 'Incident' and needs to be disabled
						return this.isTypeFieldVisible;
					}
					return !this.config.excludedFields.includes(field.name);
				}
			);
			if (this.isMajorIncidentModule && typeSectionFieldIndex >= 0) {
				formSchema.fields.splice(typeSectionFieldIndex, 0, ...typeSectionFields); // adding the extracted fields of type filed to the schema since we need to render these fields for major incident module.
			}
		}

		// To avoid duplicate api call, restricting it when formSchema is rebuilt via apply template
		if (this.fireMatchingLifecycleFetch) {
			this.retriggerChangeLifecycle(formSchema);
		}

		// 2. Collect non-mandate required-for-closure field names
		const getFieldsReqdForClosureCallback = (_field) => {
			if (!_field.required && _field.requiredForClosure) {
				this.requiredFieldsOnClose.push(_field.name);
			}
		};
		parseFieldsRecursive(formSchema.fields, getFieldsReqdForClosureCallback);

		// 3. Translate description field placeholder text if its available
		let descField = formSchema.fields.find((f) => f.name === 'description');

		if (descField) {
			translatePaths(descField, this.intl);

			//set the froala editor element id
			descField.fieldOptions.id = this.froalaEditorElementById;
			descField.fieldOptions.skipEmptyBR = true;
		}

		if (this.isTicketModule) {

			// 4. Ticket module - Set Froala options for insert canned response events
			if (descField) {
				this.updateDescFieldOptions(descField)
			}

			this.updateTicketSourceFieldChoices(formSchema);
		}

		// 5. Set requester link click callback
		this.setAddNewRequesterFieldHintComponent(formSchema);
	}

	updateTicketSourceFieldChoices(formSchema) {
		if (!this.isRenderedAsSideModal) {
			run.next(() => {
				// We need to remove Alert/Firehydrant option only in new ticket page and not from child ticket flow
				let sourceField = formSchema.fields.find((f) => f.name === 'source');
				const hiddenSourceIds = [ALERT_SOURCE_ID, FIREHYDRANT_SOURCE_ID];
				if (sourceField?.getChoices) set(sourceField, 'getChoices', sourceField.getChoices.filter(f => !hiddenSourceIds.includes(+f.id)));
			});
		}
	}

	// Create a placeholder for mkp apps in froala toolbar
	registerMkpAppPlaceholder(froalaEditorInstance) {
		froalaEditorInstance.DefineIconTemplate('mkpDescTemplate',
			'<span id=[ID]></span>'
		);

		froalaEditorInstance.DefineIcon('mkpDescIcon',
			{ ID:`mkp-placeholder-new-tkt-desc`,  template: 'mkpDescTemplate' }
		);

		froalaEditorInstance.RegisterCommand('mkpPlaceholderBtn', {
			icon: 'mkpDescIcon'
		});
		this.isMkpPlaceholderRegistered = true;
	}

	async fetchDescLocApps() {
		let mkpApps = await this.marketplaceAdapter.getApps({ location: 'new_ticket_description_editor' });
		let selectedWorkspaceId = this.isMultiWorkspaceMode ? this.selectedWorkspace : PRIMARY_WORKSPACE_DISPLAY_ID;
		let params = {
			apps: mkpApps,
			workspaceId: selectedWorkspaceId,
			placeholder: 'new_ticket_description_editor'
		}
		this.descMkpApps = this.marketplaceAppsFilter.filterWorkspaceApps(params);

		if (this.descMkpApps.length === 0) {
			// If there are no market places apps with location pointing to description field we need to make market place holder tool button display none to avoid VPAT issues
			let marketPlaceDescToolbarBtn = document.querySelector('[data-cmd="mkpPlaceholderBtn"]');
			if (marketPlaceDescToolbarBtn) marketPlaceDescToolbarBtn.remove();
		}
	}

	setAddNewRequesterFieldHintComponent(formSchema){
		let requesterField = formSchema.fields.find(f => f.name === 'requester_id') ||
				formSchema.fields.find(f => f.name === 'email-component')?.fields[0];

		if(requesterField){
			requesterField.hint = {
				helpText: requesterField.hint?.helpText,
			}
			if (!this.agentCannotAddRequester) {
				requesterField.hint['callback'] = () => {this.showCreateRequesterModal = true}
			}
		}
	}

	toggleFocusListener(remove) {
		let el = document.querySelector(`.new-${this.config.module}-form-container`);
		el?.[`${remove ? 'remove' : 'add'}EventListener`]('focus', this.scrollFieldToFocus, true);
	}

	toggleScrollListener(remove) {
		window?.[`${remove ? 'remove' : 'add'}EventListener`]('scroll', this.scrollEventListener, true);
	}

	@action
	updateDescFieldOptions(descField) {
		set(descField, 'fieldOptions', {
			...descField.fieldOptions,
			parseCannedResponsePlaceholders: true,
			workspaceId: this.selectedWorkspace, // to display workspace based data
			ticketId: null, // Null for new ticket flow, & non-null for ticket details flow,
			customEventsArray: [
				...descField.fieldOptions.customEventsArray, 	{
				event: 'insertCannedResponse', // TODO: replace with existing constant
				callback: this.insertCannedResponseContent.bind(this)
			}],
			height: this.isRenderedAsSideModal ? 140 : 275,
			replaceWithSpanForPaste: true,
			canShowBackButton: this.isRenderedAsSideModal,
			backButtonText: 'fs.tickets.child_tickets.back_to_child_tickets',
			closeAction: this.abortTicketCreationIfRenderedAsSideModal.bind(this),
			onFroalaEditorIniated: (editorInstance, froalaEditor) => {
				this.froalaEditor = editorInstance;

				// Show marketplace apps for location new_ticket_description_editor in desctiption toolbar
				if (!this.isRenderedAsSideModal) {

					this.registerMkpAppPlaceholder(froalaEditor);
					// adding run next to delay app load till description field render during pjax navigation
					// since on pjax load, marketplaceAdapter would be initialized already if we had visited any page that supports mkp app before visiting new ticket
					run.next(() => {
						if (this.marketplaceAdapter.isMarketplaceScriptInitialized) {
							this.fetchDescLocApps();
						} else {
							this.marketplaceAdapter.on?.('marketplaceReady', this.fetchDescLocApps.bind(this));
						}
					});
				}
			}
		});

		// set mkpPlaceholderBtn only in new ticket(full page) description field
		if (!this.isRenderedAsSideModal) {
			descField.fieldOptions.toolbarButtons = {
				...descField.fieldOptions.toolbarButtons,
				rightButtons: {
					...descField.fieldOptions.toolbarButtons.rightButtons,
					buttons: descField.fieldOptions.toolbarButtons.rightButtons.buttons.slice(0)
				}
			}
			descField.fieldOptions.toolbarButtons?.rightButtons?.buttons?.unshift('mkpPlaceholderBtn');
		}
	}

	/**
	 * 1) did-insert 'drawForm' - will call this (indirect pause - to wait for form Schema readiness)
	 * 2) 'init Business Rules' - will also attempt to call if isBrNotExecutedOnFormLoad (fallback)
	 */
	@action
	setBrLookupActionsAndExecute() {
		if (!this.brExecutor) {
			this.isBrNotExecutedOnFormLoad = true;
			return;
		}
		this.brExecutor.setFieldActions(this.formSchema, this.fieldActions);

		/**
		 * Skip running Business Rules when the form first loads.
		 *
		 * Reason: The status quickly changes (e.g., from "Open" to "Planning").
		 *
		 * If we run BRs now with the default status:
		 * - BRs might hide custom fields (via auto-reverse) because the condition "Status = Planning" is not yet met. 
		 * - When fields are hidden in a new record, the BR executor clears their values.
		 * - This causes template-provided default values to be lost before the lifecycle transition occurs. 
		 *
		 * By skipping this hit, we let retriggerChangeLifecycle handle the BR execution once the correct 
		 * status is set, preserving all template data.
		 *
		 */
		if (this.isChangeModule && this.hasBRSupport) {
			return;
		}
		this.executeBusinessRules();
	}

	@action
	afterFormLoad() {
		this.args.onFormLoadCallback?.();
		if (this.isInitialFormLoad && this.isMultiWorkspaceMode) {
			Promise.all([this.initBusinessRulesPromise]).then(() => {
				if (this.brHasNarrowedWorkspaces) return;
				let publishedWorkspaceIds = this.workspaces.allWorkspaces.filter(ws => { return ws.state === WORKSPACE_STATES.ACTIVE }).map(workspace => parseInt(workspace.id));
				let allowedWorkspaceIds = this.workspaces.getCurrentUserWorkspaces(false).map(workspace => parseInt(workspace.id));
				this.updateDefaultWsField([...new Set([...publishedWorkspaceIds, ...allowedWorkspaceIds])]);
			});
			this.isInitialFormLoad = false;
		}

		if(this.addedCcEmails.length) {
			run.next(() => {
				set(this.modelSchema, 'ccEmails', this.addedCcEmails);
				document.querySelector('#add-cc-btn')?.click();
			});
		}
	}

	// pause BR Execution until drawForm
	@action
	pauseBrExecution() {
		if (this.brExecutor) {
			// destroy actionProcessor instance
			this.brExecutor.actionProcessor = null;
		}
	}

	initBusinessRules(workspace_id) {
		if(this.renderType !== RENDER_TYPES.fullPage && isEmpty(workspace_id)) {
			workspace_id = this.selectedWorkspace
		}
		const prefix = customFieldNamePrefix[this.config.module];

		let url = BUSINESS_RULES_URL({
			moduleType: this.config.module,
			cfNamePrefix: (prefix ? prefix.formSchema : ''),
			workspaceId: this.isMultiWorkspaceMode ? (workspace_id || GLOBAL_WORKSPACE_DISPLAY_ID) : PRIMARY_WORKSPACE_DISPLAY_ID
		});

		return this.fetch.request(url).then((res) => {
			if (!res?.business_rules?.length) return;

      const type = this.parentTicket?.type;
			const services = {
					intl: this.intl,
					currentUserData: res?.user || {},
					flashMessages: this.flashMessages,
					moduleService: this.moduleService,
					moduleFields: this.moduleFieldsService,
					currentAccount: this.currentAccount,
					currentUser: this.currentUser,
					agentsGroups: this.agentsGroupsService,
					locationsService: this.locationsService,
					workspaces: this.workspaces,
					workspaceData: res?.workspace || {}
				},
				moduleConfig = {
					isChildTicket: this.isRenderedAsSideModal,
					isParentTypeIncident: type === INCIDENT,
					isParentTypeMajorIncident: type === MAJOR_INCIDENT,
					module: this.config.module,
					onFieldStateChange: this.onFieldStateChangeFromBR,
					onModelPropertyUpdate: this.onModelPropertyUpdateFromBR,
					prefix
				},
				brConfig = { business_rules: res.business_rules, services};

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);

			this.brFieldStates = this.brExecutor.nonFormSchemaFields;

			// If the user doesn't have asset privilege, marking "notAllowed" for asset to avoid the BR validations
			set(this.brFieldStates.config_item_ids, 'notAllowed', !this.isAssetsFeatureEnabled);

			if (this.isBrNotExecutedOnFormLoad) {
				// Set the lookup actions for the business rules
				this.setBrLookupActionsAndExecute();
			}
		});
	}

	// When single workspace option is availble, that workspace is selected by default and the workspace field made hidden
	updateDefaultWsField(wsFieldChoices = []) {
		if (this.shouldApplySingleWorkspaceFieldBehavior) {
			let wsField;
			let isBrPath = isEmpty(wsFieldChoices);
			if (isBrPath) {
				wsField = this.formSchema.fields?.find(field => field.name === 'workspace_id');
				wsFieldChoices = wsField?.getChoices?.map(choice => choice.id) || [];
			}

			if (this.wsFieldHidden && wsFieldChoices.length > 1) {
				this.wsFieldHidden = false;
				if (isBrPath) this.brHasNarrowedWorkspaces = false;
			} else if (wsFieldChoices.length === 1) {
				if (this.selectedWorkspace?.toString() === wsFieldChoices[0].toString() && this.wsFieldHidden) return;
				run.next(() => this.selectedWorkspace = wsFieldChoices[0].toString());
				run.next(() => this.formFieldUpdate(this.modelSchema, 'workspaceId', this.selectedWorkspace));
				this.wsFieldHidden = true;
				if (isBrPath) this.brHasNarrowedWorkspaces = true;
			}
			wsField && set(wsField, 'hidden', this.wsFieldHidden);
		}
	}

	executeBusinessRules(trigger, resetFieldStates = false) {
		this.brExecutor?.execute(this.formSchema, this.modelSchema, trigger, resetFieldStates, this.updateDefaultWsField.bind(this, []));
		this.updateSubmitBRStates();
	}

	updateSubmitBRStates() {
		const availableStatus = this.formSchemaHash.status?.getChoices || [];
		// based on the business rules execution the 'Status' field choices can be modified.
		// So if we don't have the 'Resolved' and 'Closed' options in the choice list
		// then we will hide those options from the Submit button dropdown as well.
		this.brSubmitResolveHidden = !availableStatus.some(status => +status.id === TICKET_STATUS_KEY_BY_VALUE.RESOLVED);
		this.brSubmitCloseHidden = !availableStatus.some(status => +status.id === TICKET_STATUS_KEY_BY_VALUE.CLOSED);
	}

	@computed('mkpSubmitResolveHidden', 'brSubmitResolveHidden')
	get submitResolveHidden() {
		return this.mkpSubmitResolveHidden || this.brSubmitResolveHidden;
	}

	@computed('mkpSubmitCloseHidden', 'brSubmitCloseHidden')
	get submitCloseHidden() {
		return this.mkpSubmitCloseHidden || this.brSubmitCloseHidden;
	}

	@action
	onYieldUpdateCallback(field, value) {
		if (this.isChangeModule) {
			// Form submit was triggered previously & model has some errors, so show error state if applicable
			const hasFormErrors = this.modelSchema.hasErrors === true;
			const hasValue = value && isPresent(value.string || value);

			let { name, stateType } = field;
			if (stateType !== 'change-planning-field') return;

			let pfFieldState = this.moduleService?.dynamicNFSFields.fields[name]?.fieldState;

			if (hasFormErrors && pfFieldState?.required === true) {
				// Reset `inValid` as value is present for this `required` planning field
				set(pfFieldState, 'inValid', !hasValue);
			}
		}
	}

	@action
	onFieldStateChangeFromBR(field, property, value) {
		if (field && this.isCaptureParentTicketDetailsSelected && property === 'hidden' && !value) {
			// Capture details from parent option is selected and field is visible

			let fieldName = field.defaultField ? camelize(field.name) : field.name;
			let correspondingFieldValueInParentTicket = this.parentTicket.get(fieldName);
			let fieldValue = this.modelSchema.get(fieldName);

			if (correspondingFieldValueInParentTicket && !fieldValue) {

				if (field.sectionParent) {
					// Field belongs to section

					let sectionParentFieldName = field.sectionParent;
					let sectionParentSelectedValue = this.modelSchema.get(sectionParentFieldName);
					if (sectionParentSelectedValue) {
						let sectionParentField = this.formSchema.fields.findBy('name', sectionParentFieldName);
						let sectionParentSelectedChoice = sectionParentField?.getChoices?.findBy('value', sectionParentSelectedValue);
						if(!sectionParentSelectedChoice?.dependentIds?.field?.includes(field.id)) {
							// section parent has selected value for which child fields doesnot contain this field, hence skipping
							return;
						}
					}
				}

				// Parent ticket has value and child ticket has no value, hence copy from parent ticket
				this.formFieldUpdate(this.modelSchema, fieldName, correspondingFieldValueInParentTicket);

				let isNestedField = field.isNested && field.inputType === 'power-select-dependent-field';
				let isSectionField = !field.isNestedField && field.inputType === 'power-select-dependent-field';
				if (isNestedField && field.fields[0]) {
					this.onFieldStateChangeFromBR(field.fields[0], property, value);
				} else if (isSectionField) {
					field.fields?.forEach(sField => {
						this.onFieldStateChangeFromBR(sField, property, value);
					});
				}
			}
		}
	}

	@action
	onModelPropertyUpdateFromBR(model, property, oldValue, newValue, extras = {}) {
		const { setOrRemoveOptions } = extras;

		run.next(() => {
			switch (property) {
				case 'status':
					this.onStatusUpdated(newValue, true);
					break;
				case 'workspaceId':
					this.onWorkspaceUpdated(model, newValue, true)
					break;
				default:
					if (this.isChangeModule && setOrRemoveOptions) {
						this.handleValueChange(model, property, newValue, oldValue);
					}
					break;
			}
		});
	}

	/**
	 *
	 * @param {*} updatedTicketModel
	 * @param {boolean} reset whether to reset form and do model rollback
	 */
	updateModelSchema(updatedTicketModel, reset = true) {
		if (reset) {
			this.modelSchema.rollbackAttributes();
			this.formReset();
		}

		if (updatedTicketModel) {
			this.modelSchema = updatedTicketModel;
			if(updatedTicketModel.sharedAttachmentIds?.length) {
				let attachments = this.store.peekAll('attachment').filter(file => updatedTicketModel.sharedAttachmentIds.includes(file.id));
				this.sharedAttachments = A(attachments);
			}
			this.attachments = updatedTicketModel.attachments?.toArray();
			this.cloudFiles = updatedTicketModel.cloudFiles?.toArray();
			this.associatedAssets = updatedTicketModel.assets || A([]);
			// Set associatedCisAndServicesIds on modelSchema for ci-services component
			if (this.isD42Enabled && updatedTicketModel.assets?.length) {
				const transformed = transformAssetsToModelFormat(updatedTicketModel.assets);
				this.modelSchema.associatedCisAndServicesIds = transformed;
			}
			updatedTicketModel.set('cloudFiles', A([])); // While saving the record we are sending attachments as cloudAttachments and no need to have cloudFiles on model
		} else {
			// clear case, we need to reset the form with default values
			this.createRecord();

			if(this.isMultiWorkspaceMode) {
				let fetchFieldsForWorkspace = this.selectedWorkspace ? +this.selectedWorkspace : GLOBAL_WORKSPACE_DISPLAY_ID;
				this.moduleFieldsLoadInstance = this.fetchWorkspaceFormFields.perform(fetchFieldsForWorkspace);
			}
		}

		this._updateWorkspaceRefModel(this.formSchema, this.selectedWorkspaceInfo);
	}

	@action
	activateAssetModal() {
		if ( this.associatedAssets.length >= MAX_ASSOCIATIONS ) {
			this.flashMessages.danger(this.intl.t('fs.assets.associate_assets.max_associations'));
			return;
		}
		this.renderAssociateAssetList = true;
	}

	@action
	abortTicketCreationIfRenderedAsSideModal() {
		if (this.isRenderedAsSideModal) {
			this.modelSchema.rollbackAttributes();
			if (this.args.cancelCallback) {
				this.args.cancelCallback(null, this.args.modal);
			}
		}
	}

	@action
	closeAssetModal(isCancelBtn) {
		if (isCancelBtn) {
			this.renderAssociateAssetList = false;
		} else {
			this.abortTicketCreationIfRenderedAsSideModal();
		}
	}

	@action
	onNewRequesterSubmit(requesterData) {
		const lastName = requesterData.lastName || '';
		const primaryEmail = requesterData.primaryEmail ? `<${requesterData.primaryEmail}>` : '';
		const phoneNumber = (requesterData.phone || requesterData.mobile) ? `(${(requesterData.phone || requesterData.mobile)})` : '';

		const newRequester = {
			details: `${requesterData.firstName} ${lastName} ${primaryEmail || phoneNumber}`,
			email: requesterData.primaryEmail,
			id: parseInt(requesterData.id),
			value: `${requesterData.firstName} ${lastName}`,
		};

		if (this.createRequesterCallback) {
			this.createRequesterCallback(newRequester);
		} else {
			this.formFieldUpdate(this.modelSchema, 'requesterId', newRequester); // When aceessed from add new requester link hint component
		}
		this.showCreateRequesterModal = false;

		document.querySelector('.add-new-requester-btn')?.focus();
	}

	@action
	cancelForm() {
		if (this.config.userHasViewPrivilege) {
			this.router.transitionTo(this.config.listView);
		} else {
			this.router.transitionTo(this.DASHBOARD_ROUTE);
		}
	}

	@action
	cancelActionInSideModalFlow() {
		this.args.cancelCallback(this.modelSchema, this.args.modal); // parent component will use this to close the side modal
	}

	resetSectionFieldChildValues(model, fieldName, currentValue) {
		let field = A(this.formSchema.fields).findBy('name', fieldName);
		if (field && field.fieldClasses === 'section-parent-field' && field.fields.length) {
			// section field parent is updated
			let previousSelectedValue = this.modelSchema.get(fieldName);
			if(previousSelectedValue === currentValue) return;
			let previousSelectedChoice = A(field.getChoices).findBy('value', previousSelectedValue);
			resetSectionChildFields(field, previousSelectedChoice, model)
		}
	}

	handleValueChange(model, property, value, oldValue) {
		if (this.isChangeModule) {
			// Change Lifecycle
			if(property === 'changeType') {
				this.changeMatchingLifeCycle(this.formSchema, this.modelSchema, value);
			}

			if(property === 'changeWindowId' && value) {
				this.updateMaintenanceWindowValues(model, value);
			}

			// reset change window id if workspace changed
			if(property === 'workspaceId' && model['changeWindowId']) {
				set(model, 'changeWindowId', null);
			}

			// Change maintenance window
			this.executeChangeMatchingWindow(this.formSchema);
		}

		this.executeBusinessRules(property);

		if (this.marketplaceAdapter.marketplaceEnabled[this.args.page]) {
			this.pushToMarketplace(property, value, oldValue);
		}
	}

	@action
	onFieldChange(model, property, value) {
		// track values when they are added
		if(property === 'ccEmails') {
			this.addedCcEmails = get(model, property);
		}

		if(property === 'type' && !SR_TYPES.includes(value)) {
			set(model, 'requestedForId', undefined);
		}

		if(property === 'changeWindowId') {
			let maintenanceWindowField = this.formSchema.fields.findBy('name', 'change_window_id');
			if(maintenanceWindowField){
				set(maintenanceWindowField.hint, 'showPlanningFieldUpdateHint', value ? true : false);
			}
		}
	}

	@action
	formFieldUpdate(model, property, value) {
		// TODO:  Have to move this as common util method
		if (property === 'requestedForId' && typeof value !== 'object') {
			value = { details: value };
		} else if(property === 'requesterId' && isPresent(value)) {
			value = handleRequesterField(value);
		}

		this.resetSectionFieldChildValues(model, property, value);

		if (!model.isDeleted) {
			const onGroupUpdated = () => {
				let workspace = this.isMultiWorkspaceMode ? this.selectedWorkspace : PRIMARY_WORKSPACE_DISPLAY_ID;
				if (isEmpty(value) && this.agentsList !== undefined) {
					let agents;
					if(workspace){
						agents = this.agentsGroupsService.agents.filter(agent => agent.deleted === false && agent.workspaceIds?.includes(+workspace));
					}
					else{
						agents = this.agentsGroupsService.agents.filterBy('deleted', false);
					}

					agents = filterAgentsByWorkspaceFuntion(agents, workspace, this.currentAccount, this.store, this.config.module);
					this.agentsList = agents.map(({ id, displayName }) => ({ id, value: displayName }));
				} else {
					value = value?.toString();
					const group = this.agentsGroupsService.groups.findBy('id', value);
					let groupAgents = group.agents.sortBy('name');
					groupAgents = filterAgentsByWorkspaceFuntion(groupAgents, workspace, this.currentAccount, this.store, this.config.module);

					this.agentsList = groupAgents
						.map((agent) => {
							if (agent.memberOf?.includes(+value)) {
								return { id: agent.id, value: agent.displayName };
							}
						})
						.filter(Boolean);
				}

				// Update agent choice list for the selected group
				this.formSchema.fields.forEach((field) => {
					if(field.name === 'type' && this.isMajorIncidentModule) {
						set(field, 'hidden', true)
					}
					if (field.name === 'responder_id' || field.name === 'agent_id') {
						if(this.agentsList.length == 0){
							set(field.fieldOptions, 'noMatchesMessage', this.intl.t('fs.tickets.NO_AGENTS_IN_SELECTED_GROUP'));
							set(field, 'getChoices', this.agentsList);
						} else {
							set(field, 'getChoices', this.agentsList);
							set(field.fieldOptions, 'noMatchesMessage', null);
						}

						if(isPresent(model.responderId) && !this.agentsList.find((agent) => +agent.id === +model.responderId)){
							set(model, 'responderId', null);
						}

						if(isPresent(model.agentId) && !this.agentsList.find((agent) => +agent.id === +model.agentId)){
							set(model, 'agentId', null);
						}
					}
				});

				this.executeBusinessRules();
			};

			const onTicketTypeUpdated = () => {
				set(model, 'requestedForId', null); // Reset Requested for field
				const requestedForField = this.formSchema.fields.findBy('name', 'requestedForId');
				if (requestedForField) set(requestedForField, 'hidden', !SR_TYPES.includes(value));
			};

			// model[property] will not work for customFields, hence using get(model, property)
			let oldValue = get(model, property);
			let isValueChanged = oldValue !== value;

			// Prop checks
			switch (property) {
				case 'groupId':
					run.next(() => onGroupUpdated());
					break;
				case 'status':
					run.next(() => this.onStatusUpdated(value, isValueChanged));
					break;
				case 'requesterId':
					// user_id is added for a usecase where email should be always sent to handle secondary email not honored for ticket creation
					value && (isEmpty(model.type) || !SR_TYPES.includes(model.type)) && this.updateDepartment.perform(value?.id || value?.user_id);
					break;
				case 'requestedForId':
					value && SR_TYPES.includes(model.type) && this.updateDepartment.perform(value?.id);
					break;
				case 'subject':
					this.subjectUpdateTask.perform(value);
					break;
				case 'type':
					run.next(() => onTicketTypeUpdated());
					break;
				case 'description':
					// When description is cleared, in that case 'value' will be SafeString({string: ''}), When string is empty we need to set to undefined otherwise validation will not happen as model.description is binded to SafeString object with empty string
					if(value && isEmpty(value.toString())) value = undefined;
					break;
				case 'workspaceId':
					run.next(() => this.onWorkspaceUpdated(model, value, isValueChanged));
					break;
			}

			// should not change the following order
			// (1) isValueChanged (detect change)
			// (2) set(model, latest value)
			// (3) execute BR with latest modelSchema if isValueChanged

			set(model, property, value);

			if (isValueChanged) {
				this.handleValueChange(model, property, value, oldValue);
			}
		}
	}

	async changeMatchingLifeCycle(formSchema, modelSchema, changeType, templateData) {
		if(modelSchema.isDeleted) {
			return;
		}

		let matchingCycle;
		let workspaceId = this.currentAccount.isSingleWsMode ? PRIMARY_WORKSPACE_DISPLAY_ID : modelSchema.workspaceId;
		let restrictMatchingLifecycleAPI = (!changeType || !workspaceId)
		if (restrictMatchingLifecycleAPI) {
			matchingCycle = { 'state_flow': {} };
		} else {
			let url = this.intl.formatMessage(LIFECYCLE_FOR_CHANGE_TYPE_URL, { workspaceId: workspaceId, change_type: parseInt(changeType) });
			matchingCycle = await this.fetch.request(url)
			.catch((errorResponse) => {
				this.handleFormSubmitFailure(errorResponse, 'FETCH_SERVICE_CALL');
				return false;
			});
		}

		if (!matchingCycle) return;

		// If BR or MKP tried setting value/set option/remove option in change type field,
		// and the value set in change type field is different from the one for which matching lifecycle api call is triggered,
		// status will be set for wrong change type lifecycle
		// So, after lifecycle api is resolved, chk for current change type (possible update by BR or CLC). if id mismatch is found, retrigger API call
		if (this.modelSchema.changeType != changeType) {
			if (!this.modelSchema.changeType) {
				matchingCycle = { 'state_flow': {} };
			} else {
				this.changeMatchingLifeCycle(formSchema, modelSchema, this.modelSchema.changeType);
			}
		}

		let statusField = formSchema.fields.find((f) => f.name === 'status');

		let matchedLifeCycle = !isObjectEmpty(matchingCycle.state_flow)
		if (matchedLifeCycle) {
			/**
			 * NOTE :
			 * 1. By this time, there is a possibility that a rogue BR could have removed the choice on `Status` field (via set/remove-options),
			 * 		which is supposed to be the initial status as per CLC.
			 * 2. So before updating `modelSchema.status` blindly (which will cause blank Status in UI),
			 * 		we have to ensure that clc initial status exists as a choice in `Status` or insert a new choice if doesn't exist,
			 * 		so that it remains visible always, avoiding any confusion to the users.
			 * 3. In the new change page, as `Status` will always be locked/disabled when CLC is active for a type,
			 * 		insertion order of the non-existent choice, would not matter and so we can unshift it safely to the top of the array.
			 */
			let clcInitialState = matchingCycle.state_flow.state_list[0]; // Ex: [{id: 1, value: "Open"}, ...]
			let clcInitialStateId = clcInitialState.id.toString();

			// 1. Check choice presence in the Status field
			if (statusField) {
				const doesInitialStateExistAsChoice = statusField.getChoices?.findBy('id', parseInt(clcInitialStateId));

				// 1.1 Insert new choice if not existing already, to avoid blank choice, before updating modelSchema.status
				// Adding isPseudo attribute to status object to identify the options manually added in code to remove later
				if(!doesInitialStateExistAsChoice) {
					clcInitialState.isPseudo = true;
					statusField.getChoices.unshiftObject(clcInitialState);
				}
			}

			// 2. Update value on  modelSchema to show selected choice in ui
			modelSchema.status = clcInitialStateId;
		} else {
			// Remove manually added options from dropdown
			// since status field will be enabled if lifecycle is not present for the selected change type, user can freely select options
			let nonPseudoChoices = statusField.getChoices?.filter((status) => !status.isPseudo);
			set(statusField, 'getChoices', nonPseudoChoices);
		}

		if (statusField) {
			set(statusField, 'changeLifeCycleStatusField', matchedLifeCycle);

			// This is to override the BR reverse state.
			if (matchedLifeCycle) {
				// a. Since the newly set status value could be a BR trigger, run once before disabling the 'status' field for CLC as final step
				this.executeBusinessRules(null, true);

				// b. When change lifecycle is matched, need to explicitly disable status as final step after BR run
				set(statusField, 'editable', false);
			} else {
				set(statusField, 'editable', true);

				/**
				 * Even if a change lifecycle is not matched for the selected type, we still 
				 * need to explicitly execute Business Rules here.
				 * This ensures the form is correctly initialized, as we skipped the initial 
				 * automatic BR execution in `setBrLookupActionsAndExecute` for Change module.
				 */
				if(this.brExecutor) {
					this.executeBusinessRules(null, true);
				}
			}
		}

		// If change type configured in template is removed via field manager/BR, intimating user that change type is no longer available
		// Because submitting the form for the above case will make change to be created with next available active change type
		if (templateData?.changeType && templateData.changeType != modelSchema.changeType) {
			this.flashMessages.clearMessages();
			this.flashMessages.warning(this.intl.t('fs.changes.errors.change_type_from_template_disabled'), { sticky: true });
		}
	}

	async executeChangeMatchingWindow(formSchema) {
		let hasMatchingWindow;
		let changeWindowField = formSchema.fields.find((f) => f.name === 'change_window_id');

		let assets = this.associatedAssets?.map(({ asset_id }) => parseInt(asset_id)) || [];
		const changeWindowObject = await getChangeMatchingWindows({
			model: this.modelSchema,
			currentAccount: this.currentAccount,
			fetchService: this.fetch,
			handleFormSubmitFailure: this.handleFormSubmitFailure,
			associatedAssets: assets,
			formFieldHash: this.moduleFieldsService[`${this.config.module}FormFieldHash`]
		});

		this.maintenanceWindows = changeWindowObject.maintenanceWindows;
		hasMatchingWindow = changeWindowObject.hasMatchingWindow;

		set(changeWindowField, 'getChoices', changeWindowObject.matchingWindows);

		if(this.modelSchema.changeWindowId && (!this.maintenanceWindows?.length || !hasMatchingWindow)) {
			set(this.modelSchema, 'changeWindowId', undefined);
		}
	}

	updateMaintenanceWindowValues(model, changeWindowId) {
		if (this.maintenanceWindows.length) {
			let maintenanceWindow = this.maintenanceWindows.find(item => item.id === changeWindowId)
			set(model, 'plannedStartDate', this.moment.moment(maintenanceWindow.start_time));
			set(model, 'plannedEndDate', this.moment.moment(maintenanceWindow.end_time));
		}
	}

	onAssetChangeCB() {
		this.isChangeModule && this.executeChangeMatchingWindow(this.formSchema);
	}

	/* newAssociatedAssets is the param from asset side modal about asset data */
	@action
	associateAssetCallback(newAssociatedAssets) {
		this.associatedAssets = [...newAssociatedAssets, ...this.associatedAssets];
		this.renderAssociateAssetList = false;
		set(this.brFieldStates.config_item_ids, 'inValid', false);
		// Update associatedCisAndServicesIds on modelSchema for ci-services component
		if (this.isD42Enabled) {
			this.modelSchema.associatedCisAndServicesIds = transformToD42ModelFormatWithObjects(this.associatedAssets);
		}
		this.onAssetChangeCB();
	}

	@action
	async onCIAssociate(payload) {
		D42_PAYLOAD_TO_ATTR_MAP.forEach(({ payloadKey, attrName }) => {
			if (payload[payloadKey]?.length) {
				const mergedIds = mergeD42Ids(this.modelSchema[attrName], payload[payloadKey]);
				set(this.modelSchema, attrName, mergedIds);
			}
		});

		// Trigger reactivity for getters that depend on modelSchema
		notifyPropertyChange(this, 'modelSchema');

		try {
			const response = await fetchD42ConfigItems(this.fetch, payload);
			if (response) {
				const assets = transformD42Response(response);
				const existingKeys = new Set(this.associatedAssets.map(a => `${a.category}-${a.item_id}`));
				const newAssets = assets.filter(asset => !existingKeys.has(`${asset.category}-${asset.item_id}`));

				this.associateAssetCallback(newAssets);
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.renderAssociateAssetList = false;
		}
	}

	get d42ModalTitle() {
		return this.intl.t('fs.d42.associations-panel.modal_header');
	}

	get d42Permissions() {
		return {
			assets: {
				edit: this.currentUser.hasAbility('manage_tickets')
			}
		};
	}

	get d42CurrentTab() {
		return {
			count: this.associatedAssets.length
		};
	}

	get d42AssociatedCisAndServicesIdsForModal() {
		// Extract only IDs from associatedCisAndServicesIds for the modal
		// Modal expects: {devices: [id1, id2], assets: [id3], resources: [id4], services: [id5]}
		if (this.modelSchema?.associatedCisAndServicesIds) {
			return extractIdsFromAssociatedCisAndServicesIds(this.modelSchema.associatedCisAndServicesIds);
		}
		return {
			devices: [],
			assets: [],
			resources: [],
			services: []
		};
	}

	@action
	deleteAsset(assetId) {
		this.associatedAssets = this.associatedAssets.filter(
			(asset) => asset.id !== assetId
		);
		this.onAssetChangeCB();
	}

	@action
	onRemoveD42Asset(linkedAsset) {
		this.associatedAssets = this.associatedAssets.filter(asset => {
			let isSelectedAsset = asset.id === linkedAsset.id && asset.apiKey === linkedAsset.apiKey;
			return !isSelectedAsset;
		});
		// Update associatedCisAndServicesIds on modelSchema for ci-services component
		if (this.isD42Enabled) {
			this.modelSchema.associatedCisAndServicesIds = transformToD42ModelFormatWithObjects(this.associatedAssets);
		}

		const mapping = D42_CATEGORY_TO_ATTR[linkedAsset.category];
		if (mapping && this.modelSchema[mapping.attr]) {
			this.modelSchema[mapping.attr] = A(this.modelSchema[mapping.attr].filter(id => id !== linkedAsset.id));
		}

		this.onAssetChangeCB();
	}

	@action
	onFileSelected(selectedFiles) {
		this.attachments.pushObjects(selectedFiles);
		set(this.brFieldStates.attachment_ids, 'inValid', false);
	}

	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@action
	skipAttachmentDeletionFromDB(attachmentId) {
		return this.parentTicket && A(this.parentTicket.attachments).findBy('id', attachmentId);
	}

	@action
	skipCloudFileDeletionFromDB(attachmentId) {
		return this.parentTicket && A(this.parentTicket.cloudFiles).findBy('id', attachmentId);
	}

	@action
	onCloudFileSelected(cloudFile) {
		this.cloudFiles.pushObject(cloudFile);
	}

	@action
	deleteCloudFile(targetFile) {
		this.cloudFiles.removeObject(targetFile);
	}

	@action
	deleteSharedFile(targetFile) {
		this.sharedAttachments.removeObject(targetFile);
	}

	@action
	async getWorkspaceFields(workspaceId) {
		if(this.isMultiWorkspaceMode && workspaceId && workspaceId !== +this.selectedWorkspace){
			this.selectedWorkspace = workspaceId;
			await this.fetchWorkspaceFormFields.perform(workspaceId);
		}
		return this.formSchema.fields;
	}

	@action
	removeInvalidCustomFieldAttrs(modelSchema){
		if(this.isMultiWorkspaceMode && this.selectedWorkspace){
			let customFieldNames = [],
				customFieldKeys = Object.keys(modelSchema.customFields);

			if(!customFieldKeys.length) return; // skip if custom fields are not configured

			const getName = ((name) => name?.split(CUSTOM_FIELDS_PREFIX)[1]);

			// get all custom field names in the current form
			this.formSchema.fields.forEach(obj => {
				if(obj.name.startsWith(CUSTOM_FIELDS_PREFIX)){
					customFieldNames.push(getName(obj.name));
				}
				// This is for adding section fields to the customFieldNames
				if(obj.fields?.length > 1) {
					obj.fields.forEach(field => {
						this.getNestedFieldsName(customFieldNames, field);
					});
				}
				// This is for adding dependent fields to the customFieldNames
				else if(obj.fields?.length){
					this.getNestedFieldsName(customFieldNames, obj.fields[0]);
				}
			});

			// remove model attributes for fields which are not present in current form
			customFieldKeys.forEach(key => {
				if(!customFieldNames.includes(key)){
					delete modelSchema.customFields[key];
				}
			});
		}
	}

	@action
	onTemplateSelected(templateSelectionData) {
		const {
			entityData: updatedTicketModel,
			templateModelData: entityTemplateModel,
			isClearAction,
			templateId
		} = templateSelectionData;

		// The below property is used to hold the template data for the current selected template
		// This is used to retain the global custom field values when the changing the client manually
		this.selectedTemplateData = entityTemplateModel;
		if (updatedTicketModel && !this.isRenderedAsSideModal) {
			const hiddenSourceIds = [ALERT_SOURCE_ID, FIREHYDRANT_SOURCE_ID];
			if (hiddenSourceIds.includes(updatedTicketModel.source)) {
				let sourceField = this.formSchema.fields.find((f) => f.name === 'source');
				updatedTicketModel.source = +sourceField.getChoices[0].id;
			}
		}

		const requester = this.modelSchema.requesterId;

		if (!this.isAssetsFeatureEnabled && updatedTicketModel) {
			// If assets feature is disabled, do not set assets on model
			updatedTicketModel.assets = null;
		}

		updatedTicketModel?.assets?.map((asset) => { asset.asset_id = asset.id; });

		// 1. fetch template related workspace form fields, if it is not selected already
		// 2. On clear in multi-workspace mode: re-fetch BRs for the ticket's active workspace — do not null workspace and fall back to Global (FS-309213)
		const isWorkspaceChanged = this.isMultiWorkspaceMode && updatedTicketModel?.workspaceId && (updatedTicketModel.workspaceId != this.modelSchema.workspaceId);
		const preClearWorkspaceId = this.modelSchema?.workspaceId ?? this.selectedWorkspace;
		if (isClearAction || isWorkspaceChanged) {
			if (isClearAction) {
				if (this.isTicketModule && this.isMultiWorkspaceMode) {
					const wsField = this.formSchema.fields?.find(field => field.name === 'workspace_id');
					const wsFieldChoices = wsField?.getChoices?.map(choice => choice.id) || [];

					if (wsFieldChoices.length > 1) {
						// Multiple workspaces available: clear the selection to allow user to pick
						this.selectedWorkspace = null;
					} else {
						// Fallback to previously selected workspace if no choices available
						this.selectedWorkspace = preClearWorkspaceId != null && preClearWorkspaceId !== ''
							? String(preClearWorkspaceId)
							: null;
					}
				} else {
					this.selectedWorkspace = null;
				}
			} else {
				this.selectedWorkspace = updatedTicketModel.workspaceId;
			}
			this.brExecutor = null;
			if (this.hasBRSupport) {
				this.initBusinessRules(this.selectedWorkspace);
			}
		}

		if(this.showWSAutocomplete) {
			// set workspace autocomplete value to empty if workspaceId is 1 (GLOBAL_WORKSPACE_DISPLAY_ID) — e.g. MSP-style workspace picker
			if (updatedTicketModel?.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
				updatedTicketModel.workspaceId = null;
				this.selectedWorkspace = null;
				this.selectedWorkspaceInfo = null;
			} else {
				this.selectedWorkspaceInfo = entityTemplateModel?.workspace?.toJSON();
			}
		}
		this.updateModelSchema(updatedTicketModel);

		// We should not reset the requester field as ticket template doesnot contain requester info
		this.modelSchema.requesterId = requester;

		if (updatedTicketModel?.departmentId) {
			this.setDepartmentField({
				id: updatedTicketModel.departmentId,
				name: updatedTicketModel.departmentName
			});
		}

		// Child ticket should be always of type Incident only
		if (this.renderType === 'child-ticket-association-flow') {
			if (this.parentTicket.type === 'Alert') {
				updatedTicketModel.type = 'Incident';
			}
		}

		this.retriggerChangeLifecycle(this.formSchema, entityTemplateModel?.changeType, entityTemplateModel);

		this.args?.onTemplateChangeCallback?.({
			entityData: updatedTicketModel,
			templateModelData: entityTemplateModel,
			templateId
		});
	}

	@action
	onTemplateTaskInitiated(task, selectedTemplate) {
		this.templateTask = task;
		this.selectedTemplate = selectedTemplate;
		this.isCaptureParentTicketDetailsSelected = false;
		this.fireMatchingLifecycleFetch = false;
		this.fireFormSchemaReset();
	}

	@action
	async captureParentTicketDetails(event, isOnLoad = false) {
		const getFieldsToCopy = (fields) => {
			if(this.fieldsCopyFromParent) {
				return fields.filter(({ name }) => this.fieldsCopyFromParent.includes(name));
			}
			return fields;
		}

		this.fireFormSchemaReset();

		// when ever capture parent ticket details field is selected/unselected we need to reset the template dropdown.
		this.selectedTemplate = null;
		const captureDetailsFromParent = isOnLoad || event.target.checked;

		if (captureDetailsFromParent) {
			this.isCopyingParentTicket = true;

			// When ever we are doing capture details from parent ticket we need to rerender the form(show shimmer and then render form)
			await timeout(0);

			// if specific fields need to override, then reusing model, instead of new model
			let clonedParentTicket = this.fieldsCopyFromParent?.length > 0 ? this.modelSchema : this.store.createRecord(this.config.module);
			const fields = getFieldsToCopy(this.formSchema.fields);

			clonedParentTicket = copyAttributesOfFormFields(this.parentTicket, clonedParentTicket, fields, {
				skipHiddenFields: true
			} );

			if(clonedParentTicket?.ccEmails?.length) {
				this.addedCcEmails = clonedParentTicket?.ccEmails.map(email => ({ details: email }));
			}

			if(this.isMultiWorkspaceMode) {
				this.checkAndOverwriteWorkspaceId(fields, clonedParentTicket);

				if(clonedParentTicket.workspaceId != this.selectedWorkspace) {
					let updatedFields = await this.getWorkspaceFields(clonedParentTicket.workspaceId);
					this.brExecutor = null;
					if (this.hasBRSupport) {
						this.initBusinessRules(clonedParentTicket.workspaceId);
					}
					copyAttributesOfFormFields(this.parentTicket, clonedParentTicket, getFieldsToCopy(updatedFields), {
						skipHiddenFields: true
					} );
				}
			}


			const requester = this.parentTicket.requester;
			if (requester && this.config.module === 'ticket') {
				clonedParentTicket.requesterId = {
					details: requester.forgotten ? requester.name : (this.parentTicket.fromEmail ? `${requester.fullName?.trim()} <${this.parentTicket.fromEmail}>` : requester.fullNameWithPhone)
				}

				if(isEmpty(this.parentTicket.fromEmail)) {
					clonedParentTicket.requesterId.id = requester.id;
				}
			}

			if (this.parentTicket.departmentId) {
				this.setDepartmentField({ id: this.parentTicket.departmentId, name: this.parentTicket?.department?.name || this.parentTicket.departmentName }, clonedParentTicket);
			}

			if (clonedParentTicket.source?.id) {
				// Parent ticket source is coming as hash but we expect number
				clonedParentTicket.source = clonedParentTicket.source.id;
			}

			if (this.parentTicket.attachments && this.config.module === 'ticket') {
				clonedParentTicket.attachments = this.parentTicket.attachments;
			}

			if (this.parentTicket.cloudFiles) {
				clonedParentTicket.cloudFiles = this.parentTicket.cloudFiles;
			}

			// Fetch assets of parent ticket
			if (this.isAssetsFeatureEnabled) {
				clonedParentTicket.assets = await this.captureAssetDetails();
			} else if(this.isD42Enabled) {
				clonedParentTicket.associatedCisAndServicesIds = await this.captureD42AssetDetails();
			}
			// should we reset form and do model rollback
			const shouldReset = !(this.fieldsCopyFromParent?.length > 0);
			this.updateModelSchema(clonedParentTicket, shouldReset);

			this.isCopyingParentTicket = false;
		} else {
			this.isCaptureParentTicketDetailsSelected = false;
			this.updateModelSchema();
			this.modelSchema.set('tags', undefined); // Since from model, we are setting default value to empty Array addon is not detecting the change and not clering the previous value. so setting to undefined using set so that addon will detect the change
		}
	}

	@action
	async captureAssetDetails() {
		// Fetch assets of parent ticket
		const assets = await this.parentTicket?.fetchAssociatedAssets();
		return assets.associated_assets.map(asset => ({
			id: asset.config_item.display_id,
			asset_id: asset.config_item.id,
			name: asset.config_item.name,
			user: {
				name: asset.config_item.user_name
			}
		}));
	}

	@action
	async captureD42AssetDetails() {
		let d24Entities = this.parentTicket.associatedCisAndServicesIds;
		if (this.isD42Enabled &&
			(d24Entities.devices?.length || d24Entities.assets?.length ||
				d24Entities.resources?.length || d24Entities.businessapps?.length)) {
			const response = await fetchD42ConfigItems(this.fetch, this.parentTicket).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				return A([]);
			});

			this.associatedAssets = response ? transformD42Response(response) : A([]);
			return transformToD42ModelFormatWithObjects(this.associatedAssets);
		}
	}

	@action
	onFocusIn() {
		this.initCtrlEnterService();
	}

	@action
	didInsertOfNewFormContainer() {
		this.toggleFocusListener();
		this.toggleScrollListener()
	}

	@action
	scrollFieldToFocus(evt) {
		let isKeyboardUser = document.body.classList.contains('keyboard-user');
		if (isKeyboardUser && evt?.target?.tagName !== 'FORM') { // Some time on clicking of auto-complete dropdown form is getting focused instead of autocomplete field
			let target = evt.target;
			const headerHeight = 64;
			const footerHeight = 68;

			scrollFieldToFocus(target, headerHeight, footerHeight);
		}
	}

	@action
	scrollEventListener() {
		if (!this.stickyTarget) {
			this.stickyTarget = document.querySelector(
				`.new-${this.config.module}-form-container .form-footer`
			);
		}

		if(window.innerHeight + window.pageYOffset >= document.body.offsetHeight) {
			this.stickyTarget?.classList.add('reached-bottom');
		} else {
			this.stickyTarget?.classList.remove('reached-bottom');
		}
	}

	@action
	closeWsInfoBanner() {
		this.ticketsCommonStorage.set('hideWsInfoTicket', 'true');
	}

	_updateWorkspaceRefModel(schema, selectedWorkspace) {
		const workspaceFieldConfig = schema.fields.find(field => field.name === 'workspace_id');
		if (workspaceFieldConfig?.switchToAutocomplete) {
			// Reflect current selection in autocomplete control; clear when null
			workspaceFieldConfig.fieldOptions.selectedOption = selectedWorkspace;
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();

		this.addedCcEmails = [];

		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.interfaceValue, this, this.dynamicFormSchema);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setSubmitBtnOptions, this, this.modifySubmitOptions);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setOptions, this, this.setOptionsHandler);

		if (this.isChangeFullPage) {
			this.changesService.off('saveChangeFromMatchingWindows', this, this.saveChangeFromMatchingWindows);
			this.changesService.off('handleFormSubmitFailure', this, this.handleFormSubmitFailure);
		}

		// remove record from store
		this.modelSchema && this.modelSchema.isNew && this.modelSchema.unloadRecord();

		if(!this.isRenderedAsSideModal) {
			this.toggleFocusListener(true);
			this.toggleScrollListener(true);
			this.stickyTarget = null;
		}
	}
}
