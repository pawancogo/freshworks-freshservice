import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, set, get, computed, setProperties } from '@ember/object';
import { assert } from '@ember/debug';
import { run } from '@ember/runloop';
import { htmlSafe } from '@ember/template';
import { isPresent } from '@ember/utils';
import { pluralize } from 'ember-inflector';
import { camelize, decamelize } from '@ember/string';
import { task, waitForProperty } from 'ember-concurrency';
import { buildValidations, validator } from 'ember-cp-validations';
import { equal, reads } from 'macro-decorators';
import { handleScrollToInvalidNFSField } from 'freshservice/utils/tcpr/common';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { PLANNED_EFFORT_REGEX, PLANNING_FIELDS, PLANNING_DATE_FIELDS } from 'freshservice/constants/workload';
import { MODULE_PLANNING_FIELD_KEY, MODULE_SOLUTION_FIELD_KEY } from 'freshservice/constants/common/planning-fields';
import { ARTICLE_TYPE_TO_BR_FIELD } from 'freshservice/constants/solutions/article';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import { normalizeResponse } from 'freshservice/components/ui-components/common-module/alter-workspace/move-form-fields/utils';

import {
	BUSINESS_RULES_URL,
	customFieldNamePrefix,
	getBRSupportedModules,
	MOVE_BR_SUPPORTED_MODULES
} from 'freshservice/constants/business-rule-executor';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { URLS } from 'freshservice/constants/search';

import { handleTicketFormSubmitFailure } from 'freshservice/utils/ticket-details-util';
import {
	getClosureStatusValuesByModule,
	getDependentFieldForSuggestedFieldByModule,
	getFieldSuggesterTogglePath,
	getNonNullDefaultFieldValuesByModule,
	getTypesByModule
} from 'freshservice/constants/property';
import { CUSTOM_FIELDS_PREFIX, NEW_ENTITY_FORM_CALLBACK } from 'freshservice/constants/common/form-callbacks/new-entity';
import { BUSINESS_AGENT_RESTRICTED_MODULES, CLOSURE_RULE_SUPPORTED_MODULES } from 'freshservice/constants/modules';
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { LIFECYCLE_SUPPORTED_MODULES } from 'freshservice/constants/lifecycle-handler';

import fieldsBuilder from 'freshservice/utils/fields-builder';
import { processSectionFieldsValidation } from 'freshservice/utils/form-field-utils/section-fields';
import { handleNestedFieldUpdate, processNestedFieldValidations } from 'freshservice/utils/form-field-utils/nested-field-validations';
import { parseFieldsRecursive } from 'freshservice/utils/form-field-utils/common';
import { conditionalLogger } from 'freshservice/utils/common';
import populateValidations from 'freshservice/utils/populate-validations';
import { PROPERTIES, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';
import { MarketplaceConstants, isMkpSupported } from 'freshservice/constants/marketplace-util';
import { CONFIRMATION_MODAL_CONFIGS, INCIDENT, CLOSURE_RULE_CONFIGS, ORPHAN_TICKET } from 'freshservice/constants/tickets/details';
import { ALERT_SOURCE_ID, FIREHYDRANT_SOURCE_ID, SR_TYPES, SERVICE_REQUEST } from 'freshservice/constants/ticket';
import { recalculateAgentsByGroup, getAssignedAgent } from 'freshservice/constants/common/form-callbacks/common';
import { WIDGET_SIDEBAR } from 'freshservice/constants/widgets-sidebar/common';
import { LOCATION_LOOKUP_SOURCE_ID, LOCATION_LOOKUP_API } from 'freshservice/constants/common/form-field-configs/default';
import { MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import { updateAutoRefreshFields, setConflictInForm, findChildrenFields, triggerMarketplaceEvent, focusField } from 'freshservice/utils/tcpr/advanced-auto-refresh';
import { RELEASE_STATUS_ID_BY_VALUE } from 'freshservice/constants/releases/common';
import BrowserUtils from 'freshservice/utils/browser-utils';
import LifecycleHandler from 'freshservice/Class/lifecycle-handler';
import { TFS_CUSTOM_FIELDS_FLAG, TFS_V2_FLAG } from 'freshservice/constants/admin/tfs-constants';

const DEFAULT_PROP_FIELDS = ['departmentId', 'impact', 'priority', 'urgency', 'responderId'];

/**
 * class AppComponentsTcprCommonPropertyFormComponent
 * @public
 *
 * @description
 * - Contains support for ticket properties form render (derived from new form)
 * - Reused for Problem & Change details page property form
 *
 * @param {Object} config - Module configuration
 * @param {Object} modelSchema - model object
 */
export default class AppComponentsTcprCommonPropertyFormComponent extends Component {
	config = this.args.config;
	reloadBaseComponent = this.args.reloadBaseComponent;
	closureStatuses = getClosureStatusValuesByModule(this.config.module);
	moduleTypes = getTypesByModule(this.config.module, this.intl);
	nonNullDefaultFieldValuesHash = getNonNullDefaultFieldValuesByModule(this.config.module);
	dependentFieldForSuggestedFields = getDependentFieldForSuggestedFieldByModule(this.config.module);

	@reads('currentUser.isRtl') isRtl;
	@reads('args.isAlert') isAlertTicket;
	@equal('config.module', 'change') isChangeModule;
	@equal('config.module', 'ticket') isTicketModule;
	@equal('config.module', 'release') isReleaseModule;
	@equal('config.module', 'problem') isProblemModule;

	@service intl;
	@service fetch;
	@service store;
	@service router;
	@service workspaces;
	@service inViewport;
	@service currentUser;
	@service propertyForm;
	@service reloadModels;
	@service flashMessages;
	@service widgetsSidebar;
	@service currentAccount;
	@service closureRuleConfigs;
	@service marketplaceAdapter;
	@service marketplaceEventApi;
	@service freddyAddons;
	@service('metrics.tfs') tfsMetrics;
	@service('changes') changesService;
	@service('locations') locationsService;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.ctrl-enter') ctrlEnterService;
	@service('sockets.advanced-auto-refresh') advancedAutoRefresh;
	@service reloadModels;
	@service workspaces;
	@service moment;

	@tracked requiredFieldsOnClose = A([]);
	@tracked submitBtnRenderInPlace;
	@tracked componentReloadNeeded = false;
	@tracked customFieldsObj = { ...this.modelSchema.customFields };
	@tracked hasDirtyChanges = false;
	@tracked cannotSubmit = false;
	@tracked deletedSourceValue = null;
	@tracked disabledChangeTypeValue = null;
	@tracked invalidSectionFields = null;
	@tracked showFieldsSuggestion = false;
	@tracked togglePredictionState = false;
	@tracked suggestedFields = {};
	@tracked oldSuggestedFieldsValues = {};
	@tracked suggestionsAcceptedList = new Set();
	@tracked updateSuccessful = false;
	@tracked showErrors = false;
	@tracked typeChangeConfirmActionName;
	@tracked statusChangeConfirmActionName;
	@tracked canReExecuteLifecycle = true;
	@tracked fieldTooltips;
	@tracked freddySuggestedFields = A([]);
	@tracked showFreddySuggestionPopOver = false;
	@tracked showConflictPreviewModal;
	@tracked conflictPreviewModalParams;

	brExecutor;
	fieldActions = {};
	formSchemaHash = {};
	lifecycleHandler = null;
	departmentIdNameMap = {};
	updatedCustomProperties = {};
	updatedDefaultProperties = {};
	customMultiSelectNameIdMap = {};
	fieldNameToHintComponentMap = {};
	propertiesLoadedEventPublished = false;
	setModelWithSuggestedFields = false;

	hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.config.module);
	allowBRToExecuteFromOutsidePropPane = this.isChangeModule || this.isTicketModule || (this.isProblemModule && this.hasBRSupport);
	shouldValidatePlanningFields = this.isChangeModule || (this.isProblemModule && this.hasBRSupport);
	hasClosureRuleSupport = CLOSURE_RULE_SUPPORTED_MODULES.includes(this.config.module);
	hasLifeCycleSupport = LIFECYCLE_SUPPORTED_MODULES.includes(this.config.module);
	popperOptions = {
		modifiers: {
			applyStyle: {
				enabled: true,
				fn: (popoverData) => {
					this.setCardPosition(popoverData);
				}
			}
		}
	};
	freddyBannerChevronIcon = this.isRtl ? 'chevron-left' : 'chevron-right';
	freddyBannerArrowIcon = this.isRtl ? 'arrow-left' : 'arrow-right';

	// Used in formFieldUpdate -  Commonly shared between modules
	propNameIdentifier = {
		'groupId': async (model, property, value) => {
			if (value) {
				value = parseInt(value);
				set(model, property, value);
				if (model.responderId)
					this.checkAndClearAgent(model, value, model.responderId);
			} else {
				model[property] = null;
			}

			//When SW is trying to refresh the agent groups, the ember store will be empty for agents/groups at one point. If the property form is rendering at the point, page throws error. Added waitforproperty to resolve this.
			await waitForProperty(this.reloadModels, 'moduleFetchTracker.agentGroupFetchPending', false);

			let skipAddingEmptyChoice = model.responderId && this.invalidAgentMapping(model.responderId, value);

			let filterByWorkspaceId = this.modelSchema.workspaceId || !this.currentAccount.isMultiWorkspaceMode && PRIMARY_WORKSPACE_DISPLAY_ID;
			const restrictBusinessAgents = this.workspaces.getWorkspacePropertyById(this.modelSchema.workspaceId, 'isBizAgentsRestricted')
				|| BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.config.module);

			let agentsList = recalculateAgentsByGroup(
			  { agentsGroups: this.agentsGroupsService, intl: this.intl, restrictBusinessAgents, module: this.config.module },
			  value, 'value', skipAddingEmptyChoice, filterByWorkspaceId
			);

			// Add current tickets agent to choice if not available in agentsList
			// Note: This is to render agent value in property pane if ticket has agent who does not belong to tickets group.
			if (!model.changedAttributes()?.['groupId'] || this.hasAgentGroupConflict) {
				agentsList = this.addAssignedAgentToAgentChoices(skipAddingEmptyChoice, agentsList, model);
			}

			const agentField = A(this.formSchema.fields).findBy('name', 'responder_id');
			set(agentField, 'getChoices', agentsList);

			this.executeBusinessRules(); // to handle setoptions after above method
		},
		'type': (model, property, value) => {
			set(model, property, value);
			this.componentReloadNeeded = !!model.changedAttributes()[property];
		},
		'responderId': (model, property, value) => {
			set(model, property, value ? parseInt(value) : null);
		},
		'source': (model, property, value) => {
			set(model, property, parseInt(value));
		},
		'status': (model, property, value) => {
			if(model[property] !== value) {
				value = parseInt(value);
				set(model, property, value);
				// Handling validations on `Resolve` or `Close`
				this.onStatusUpdate(value);
			}
		},
		'default': (model, property, value) => {
			if (property.startsWith(CUSTOM_FIELDS_PREFIX)) {

				let customFieldName = property.slice(CUSTOM_FIELDS_PREFIX.length);

				let oldValue = get(this.customFieldsObj, `${customFieldName}`);

				if (oldValue != value) {
					this.hasDirtyChanges = true;
					model.hasCustomFieldDirtyChanges = this.hasDirtyChanges;
				}
			}
			set(model, property, value);
		}
	};

	changePropertyFormTooltipOptions = {
		position: 'top',
		popperContainer: '.change-details-sidebar' // Attaching to body can cause horizontal scroll
	};

	modifiedChangeTypeHint = {
		helpText: this.intl.t('fs.changes.details.change_type_modify_tooltip'),
		tooltipOptions: this.changePropertyFormTooltipOptions
	};

	get isInvalidEntity() {
		return this.model.spam || this.model.deleted;
	}

	get btnDisabled() {
		return !(this.modelSchema.hasDirtyAttributes || this.hasDirtyChanges) || this.cannotSubmit || this.autoRefreshDisableSubmit || this.autoRefreshRunning;
	}

	get modelSchema() {
		return this.args.model;
	}

	get formLoaded() {
		return (
			!this.agentsGroupsService.isRunning &&
			!this.loadDependencies.isRunning &&
			!this.locationsService.isRunning
		);
	}

	get shouldPopulateSuggestedFields() {
		return this.config.editable && this.hasFieldsSuggester;
	}

	get fieldsSuggesterLoading() {
		return this.fetchSuggestedFields.isRunning || this.togglePrediction.isRunning;
	}

	get shouldShowToggleSwitch() {
		return this.config.editable && this.showFieldsSuggestion && !this.updateSuccessful && this.freddySuggestedFields.length;
	}

	get accordionTitle() {
		return this.intl.t(`fs.${this.config.module}s.properties`);
	}

	get submitSuccessMessageByModule() {
		const msgIdentifier = {
			'ticket'  : this.intl.t('fs.tickets.details.update_success_message'),
			'problem' : this.intl.t('fs.problems.details.update_success_message'),
			'change'  : this.intl.t('fs.changes.details.update_success_message'),
			'release'  : this.intl.t('fs.releases.details.update_success_message'),
		}

		return msgIdentifier[this.config.module]
	}

	get hasFieldsSuggester() {
		return this.args.hasFSEnabled;
	}

	get propertiesWidgetId() {
		return WIDGET_ID_BY_NAME[PROPERTIES];
	}

	get lifecycleData() {
		return this.args.lifecycleData;
	}

	get showCustomerFields() {
		return this.modelSchema.isSharedWithoutModuleAccess;
	}

	get isAccordionDisabled() {
		return this.modelSchema.isSharedWithoutModuleAccess;
	}

	get changeTypeFieldHtmlElement() {
		return document.querySelector('.change-property-form [formserv-field-name="changeType"]');
	}

	get hasMoveV2Enabled() {
		return MOVE_BR_SUPPORTED_MODULES.includes(this.config.module);
	}

	getFieldElementForTooltip(fieldSelector) {
		const selectors = [
			'.checkbox-field label',
			' .date-picker-wrapper',
			' .ember-power-select-trigger',
			' input',
			' textarea'
		];

		let element = null;
		for (const selector of selectors) {
			element = element || document.querySelector(`${fieldSelector}${selector}`);
		}
		return element;
	}

	get isChangeTypeFieldModified() {
		let validateChangedAttributes = () => {
			const [oldValue, newValue] = this.modelSchema.changedAttributes()?.['changeType'] || [];

			// We need to parseInt here as type field value in oldValue and newValue are not of same type
			return newValue && parseInt(oldValue) !== parseInt(newValue);
		}

		return this.modelSchema.hasDirtyAttributes && this.modelSchema.changeType && validateChangedAttributes();
	}

	get canInviteAgents() {
		return !this.currentAccount.accountData?.im_sandbox &&
			!this.currentAccount.isSandbox &&
		  this.config.module === 'ticket' &&
			this.modelSchema.workspaceId == PRIMARY_WORKSPACE_DISPLAY_ID &&
			this.currentAccount.subscription.account_in_trail &&
			this.currentUser.hasAbility('manage_agents');
	}

	get autoRefreshUpdatedFields() {
		return this.advancedAutoRefresh.fieldsUpdated;
	}

	get hasAgentGroupConflict() {
		return this.formSchemaHash?.responder_id?.fieldConflict || this.formSchemaHash?.group_id?.fieldConflict;
	}

	get autoRefreshDisableSubmit() {
		return this.advancedAutoRefresh.disablePropertySubmit;
	}

	get autoRefreshLastUpdate() {
		return this.advancedAutoRefresh.lastUpdate;
	}

	get autoRefreshRunning() {
		return this.advancedAutoRefresh.storeChangesYetToPush && (this.autoRefreshTimer >= 0);
	}

	get autoRefreshTimer() {
		return this.advancedAutoRefresh.timer;
	}

	get updateButtonText() {
		return this.autoRefreshRunning
			? htmlSafe(this.intl.t('fs.tcpr_common.details.auto_refresh.aar_refresh_in_msg', {t:this.autoRefreshTimer}))
			: this.intl.t('fs.form.button.update');
	}

	get isTfsCustomFieldEnabled() {
		return this.currentAccount.hasTempFeature(TFS_CUSTOM_FIELDS_FLAG);
	}

	get isTFSv2() {
		return this.currentAccount.hasTempFeature(TFS_V2_FLAG);
	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('togglePredictionState')
	get formSchema() {
		let fields = this.moduleFieldsService[`${this.config.module}FormFields`];

		if (fields) {
			fields = fields.rejectBy('name', 'workspace_id');

			let options = {
				model: this.modelSchema,
				module: this.config.module,
				defaultFieldMap: this.config.fieldsMap,
				excludedFields: this.config.excludedFields,
				fieldConfig: this.config.fieldConfig,
				allowRenderLikeSIC: this.config.allowRenderLikeSIC,
				hasEditPermission: this.config.editable,
				locationLookupApiLink: `${this.fetch.host}${LOCATION_LOOKUP_API}`,
				shouldUsePosition: true,
				isAlert: this.isAlertTicket,
				workspaceId: this.modelSchema.workspaceId,

				subModule: this.modelSchema.type,
				formType: this.config.formType,
				showCustomerFields: this.showCustomerFields
			}

			// in details page need to show source irrespective of admin setting
			// to show that we are making changes to source field which makes the field dirty
			let sourceField = A(fields).findBy('name', 'source');
			if(sourceField) {
				set(sourceField, 'displayedToAgents', true);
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

			this.updateLocationLookupFields(schema);

			this.formFieldsCallback(schema);
			schema.formOptions = {
				allowRenderLikeSIC: this.config.allowRenderLikeSIC,
				reApplyValidations: true,
				allowMissingOrRenamedChoice: true,
				setLabelTitle: true
			};

			run.next(() => {
				// eslint-disable-next-line ember/no-side-effects
				this.customMultiSelectNameIdMap = this.marketplaceEventApi.prepareCustomMultiselectMap(this.formSchema.fields);
				// eslint-disable-next-line ember/no-side-effects
				this.departmentIdNameMap = this.marketplaceEventApi.prepareDepartmentMap(this.moduleFieldsService[`${this.config.module}FormFieldHash`].department);
				// reverting changes done above so model becomes clean
				sourceField?.hasDirtyAttributes && (sourceField.rollbackAttributes());
			});

			if(this.modelSchema.type === MAJOR_INCIDENT) {
				schema.fields.forEach((field) => {
					if (field.name === 'type' && field.fields?.length) {
						let choices = field.getChoices.map((ticketType) => ticketType.value);
						if (!choices.includes(MAJOR_INCIDENT)) {
							field.fields = [];
						}
						setProperties(field, {
							editable: false,
							position: -8
						});
					}
					if (field.name === 'impact') {
							setProperties(field, {
								position: -9
							});
					}
				field.fields?.forEach(sectionField => {
					setProperties(sectionField, {
						fieldClasses: 'mim-dependent-first-field'
					});
				});
				})
			} else {
				schema.fields.forEach((field)=> {
					if(field.name === 'type') {
						field.getChoices = field.getChoices.filter((ticketType) => ticketType.value !== MAJOR_INCIDENT);
					}
				})
			}

			if (this.togglePredictionState) parseFieldsRecursive(schema.fields, this.updateFormFields);
			return schema;
		}

		// default case
		return { fields: [] };
	}

	@action updateFormFields(field) {
		this.addSuggestedFieldsToForm(field);
		this.updateFormSchemaHash(field);
	}

	updateLocationLookupFields() {

	}

	getSchemaLookupHash() {
		parseFieldsRecursive(this.formSchema.fields, this.updateFormSchemaHash.bind(this));
	}

	updateFormSchemaHash(field) {
		this.formSchemaHash[field.name] = field;
	}

	get showCloseAlert() {
		return !(this.closureRuleConfigs.isClosureRuleEnabled(
			this.args.page, this.args.modelType,
			CLOSURE_RULE_CONFIGS.closed.status,
			CLOSURE_RULE_CONFIGS.closed.options));
	}

	hasConflictWithLifeCycle(fieldName, action) {
		if(!this.hasLifeCycleSupport || !this.lifecycleHandler) return false;

		const { allowAction } = this.lifecycleHandler.checkLifeCycleConflict(fieldName, action);
		return !allowAction;
	}

	addAssignedAgentToAgentChoices(skipAddingEmptyChoice, agentsList, model) {
		if (skipAddingEmptyChoice) {
			let currentAgent = getAssignedAgent({ agentsGroups: this.agentsGroupsService }, model.responderId);
			const currentAgentExist = agentsList.some(agent => agent.id === currentAgent.id);
			if (currentAgent && !currentAgentExist) {
				agentsList = [...agentsList, currentAgent];
			}
		}

		return agentsList;
	}

	/*
	 interfaceFormProperties - Data from the marketplace app is set in mkpAdapter Service.
	 Once it is set, the hash is iterated to find the form field and the relevant operation (visibility, accessibility) is performed.
	 We are using evented service and it is initialized in constructor
	*/

	dynamicFormSchema(options, actionName) {

		let _setHiddenAndDisablePropsOfFormSchema = (fieldName, propertyName, value) => {

			// If there is conflict with lifecycle, skip MKP action as lifecycle has precedence
			if (this.hasConflictWithLifeCycle(fieldName, actionName)) return;

			let field = this.formSchemaHash[fieldName];

			if (field) {
				set(field, propertyName, value);

				if (field.isNestedField) {
					let leveltwo = field.fields[0];
					let levelThree = leveltwo.fields[0];

					set(leveltwo, propertyName, value);
					set(levelThree, propertyName, value);
				}
			}
		}

		if (this.isChangeModule) {
			let fieldName = options.field;
			let shouldUpdateSchema = ['hide', 'show', 'enable', 'disable'].includes(actionName); // If we support archived in future we may need to update this condition to skip enable and disable if model is archived

			if (shouldUpdateSchema) {
				let propertyName = ['hide', 'show'].includes(actionName) ? 'hidden' : 'editable';
				let value = ['hide', 'enable'].includes(actionName);
				if (fieldName === 'defaultFields') {
					let defaultFields = ['status', 'priority', 'impact'];
					defaultFields.forEach(defaultFieldName => _setHiddenAndDisablePropsOfFormSchema(defaultFieldName, propertyName, value));
				} else {
					_setHiddenAndDisablePropsOfFormSchema(fieldName, propertyName, value);
				}
			}
		} else {
			let data = this.marketplaceAdapter.interfaceFormProperties[this.args.page];
			let key;

			for (key in data) {
				let splitKey = key.split('-');
				let fieldName = splitKey[0];
				let propertyName = splitKey[1];

				// For hide/show and enable/disable entry, property in MarketplaceConstants.interfaceActions would be 'hidden'/'editable' respectively
				// For an archived entity restrict enable/disable mkp event
				let shouldUpdateSchema = this.modelSchema.archived
					? propertyName === 'hidden'
					: ['hidden', 'editable'].includes(propertyName);

				if (shouldUpdateSchema) _setHiddenAndDisablePropsOfFormSchema(fieldName, propertyName, data[key]);
			}
		}
	}

	/*
	interfaceFormProperties - Data from the marketplace app is set in mkpAdapter Service.
	Once it is set, the hash is iterated to find the form field and the set value opertation is performed.
	We are using evented service and it is initialised in constructor
	*/
	setMarketplaceValue(options) {
		if (this.isValidMKPSupportedField(options.field)) {

			let setValueForField = (fieldName, value) => {
				let lookupHash = this.formSchemaHash;

				if (this.isValidMKPSupportedField(fieldName)) {
					if (['plannedStartDate', 'plannedEndDate'].includes(fieldName)) {
						value = this.moment.moment(value);
					}

					if((fieldName in this.modelSchema) || (fieldName in lookupHash)) {
						this.formFieldUpdate(this.modelSchema, fieldName, value);
					}
				}
			};

			if (this.isChangeModule) {
				const { field, fieldValue } = options;

				// If there is conflict with lifecycle, skip MKP action as lifecycle has precedence
				if (this.hasConflictWithLifeCycle(field, 'setValue')) return;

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

	isValidMKPSupportedField(field) {
		let formType = `${this.config.module}_property`;
		return MarketplaceConstants.ALLOWED_MKP_FIELDS[formType].includes(field) || field.startsWith(CUSTOM_FIELDS_PREFIX)
	}

	initMarketplaceActions(options) {
		if (options.field == 'updateProperties')
			this.onSubmitClick(this.modelSchema);
	}

	constructor() {
		super(...arguments);
		this.setChildReference();

		// Assert mandatory params
		assert(
			'Module config data is required to render the form',
			isPresent(this.args.config)
		);

		assert(
			'Model data is required to render the form',
			isPresent(this.args.model)
		);

		this.loadDependencies.perform();

		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.config.module)}`);

		// Setting shortcuts context
		const serviceName = (this.config.module === 'ticket') ? 'ticket-details' : 'pcr-details';
		let shortcutsService = getOwner(this).lookup(`service:keyboard-shortcuts.${serviceName}`);
		shortcutsService.context = {
			focusProperties: () => this.focusProperties(),
		};

		this.propertyForm.on('triggerClosureStatusValidation', this, this.onStatusUpdate);
		this.propertyForm.on('validationFailure', this, this.onValidationFailure);
		this.propertyForm.on('resetCustomFields', this, this.resetCustomFieldsCB);
		this.propertyForm.on('resetDataAfterUpdateSuccess', this, this.resetDataAfterUpdateSuccess);

		if (this.isChangeModule) {
			// Since Br execution needs to be triggered from outside prop pane context,
			// & where BR conditions - can contain planning fields, maintenance window fields
			this.changesService.on('saveChangeFromAssetCollision', this, this.updateModelSchema);
			this.propertyForm.on('mandateFieldsFromCloseFailure', this, this.mandateFieldsBasedOnStatus);

		}

		if(this.allowBRToExecuteFromOutsidePropPane) {
			// Since Br execution needs to be triggered from outside prop pane context,
			// & where BR conditions - can contain planning fields, maintenance window fields
			this.propertyForm.on('triggerBrExecution', this, this.executeBusinessRules);
			this.propertyForm.on('triggerDynamicNFSFieldsValidation', this, this.validateDynamicNFSFields);
		}

		// Restrict setValue and updateProperty events on archived entities
		if(!this.modelSchema.archived) {
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
			this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceActions);
		}

		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.interfaceValue, this, this.dynamicFormSchema);
		this.marketplaceAdapter.on(MarketplaceConstants.emitableEvents.setOptions, this, this.setOptionsHandler);
	}

	setOptionsHandler(field, values) {
		let keyToCompare = field === 'type' ? 'value' : 'id';
		let expectedChoices = this.formSchemaHash[field].getChoices.filter(choice => values.includes(choice[keyToCompare].toString()));
		set(A(this.formSchema.fields).findBy('name', field), 'getChoices', expectedChoices);
	}

	handleAutoRefreshFields(schema) {
		// Highlight and show tooltips for fields updated through auto refresh
		this.fieldTooltips = [];
		updateAutoRefreshFields(schema.fields, this.fieldTooltips, this.autoRefreshUpdatedFields, this.updatedCustomProperties, this.intl, this.config);
		// Show conflict for fields updated through auto refresh that had unsaved change
		setConflictInForm(schema.fields, this.autoRefreshUpdatedFields, this.intl);
		this.checkDirtyChangesCustomFields();
	}

	checkDirtyChangesCustomFields() {
		if (Object.keys(this.updatedCustomProperties).length === 0) {
			this.hasDirtyChanges = false;
		}
	}

	@(task(function* () {
		yield this.agentsGroupsService.taskInstance;

		let workspaceID = this.modelSchema.workspaceId ? this.modelSchema.workspaceId : null;

		yield this.moduleFieldsService.fetchModuleFields.perform(this.config.module, null, workspaceID);


		// initialize fetch locations if module_lookup_field is enabled and has at least one location lookup field

		const hasAnyLocationLookupField = A(this.moduleFieldsService[`${this.config.module}FormFields`]).findBy('lookupConfig.data_source', LOCATION_LOOKUP_SOURCE_ID);
		if (hasAnyLocationLookupField)
			this.locationsService.fetch();


		if (this.shouldPopulateSuggestedFields) {
			yield this.fetchSuggestedFields.perform();
			this.args.fieldSuggestionCB?.(this.showFieldsSuggestion && this.togglePredictionState);
		}

		// If agent dont have edit access, no need to fetch closure rules configs.
		if(this.hasClosureRuleSupport && this.config.editable) {
			yield this.closureRuleConfigs.fetchConfigs.perform();
		}

		this.closureFieldsValidation(this.modelSchema.status);
		this.setValidations();

		this.args.afterFieldsFetchedCallback?.();

		if (this.hasBRSupport) {
			this.initBusinessRules();
		}

		if (this.hasLifeCycleSupport) {
			this.initLifecycle();
		}
		this.getSchemaLookupHash();
		if (this.showFieldsSuggestion) {
			this.populateModelWithSuggestedFields();
			this.prepareFreddySuggestedFields();
		}
	}).drop()) loadDependencies;

	@(task(function* () {
		const TOGGLE_PATH = getFieldSuggesterTogglePath(this.config.module);
		this.togglePredictionState = !this.togglePredictionState;
		this.setUpdateButtonAttributes();
		let options = {
			method: 'POST',
			body: {
				'display_id': this.modelSchema.displayId,
				'state': this.togglePredictionState
			}
		};
		yield this.fetch.request(TOGGLE_PATH, options);
		this.setModelWithSuggestedFields = this.togglePredictionState;
		if (this.togglePredictionState) {
			yield this.fetchSuggestedFields.perform();
			this.populateModelWithSuggestedFields();
			this.freddySuggestedFields = A([]);
			this.prepareFreddySuggestedFields();
		} else {
			this.resetSuggestedFields();
		}

		this.args.fieldSuggestionCB?.(this.togglePredictionState);
	}).drop()) togglePrediction;

	@action
	onFieldChange(model, property, value, object) {
		this.args.onFieldChangeCallback?.(model, property);

		// If updated field is not nested, no need to trigger handleNestedFieldUpdate.
		// handleNestedFieldUpdate - this should be executed for L1, L2 L3 dependant fields.
		// Since both formSchema and moduleFieldServiceHash doesn't contain L2 and L3 fields directly, accessing it from onFieldChange callback argument
		if (object.schema?.isNested) {
			handleNestedFieldUpdate(model, property, this.formSchema);
		}

		if (this.hasLifeCycleSupport) {
			// Dont fetch lifecycle data if change type is null.
			if (property === 'changeType' && model.changeType) {
				this.canReExecuteLifecycle = false;
				this.lifecycleHandler?.getLifecycleDataByChangeType(model, this.args.onLifecycleDataUpdate);
			}
			if (property === 'status') {
				this.mandateFieldsBasedOnStatus(model);
			}
		}

		// Release module:
		// -- Status = 'X' -> 'Completion' value change, has to throw user confirmation modal
		// 		allowing to update work start and end date, and delegates the next action (form submit)
		// 		to it, as a callback.
		// -- Same applies to 'Mark as Completed' quick action in details page
		if (this.isReleaseModule) {
			const isStatusCompleted = property === 'status' && +value === RELEASE_STATUS_ID_BY_VALUE['COMPLETED'];

			if (isStatusCompleted) {
				const prevModelStatus = model.changedAttributes()?.status?.[0] || object.value;

				// on confirm
				const next = async () => {
					await this.onSubmitClick(this.modelSchema);
				};

				// on cancel
				const rollback = () => {
					this.modelSchema.status = prevModelStatus;
					this.closureFieldsValidation(this.modelSchema.status);
				};

				/**
				 * Delegate the confirmation modal handling flow to the details page component,
				 * ensuring it receives the current component's contextual data, for both success and failure cases.
				 */
				this.moduleService?.triggerCompletionConfirmationFlow(this.modelSchema, { next, rollback });
			}
		}
	}

	/**
	 * @description
	 * callback on AAR event
	 */
	@action
	autoRefreshCB() {
		this.handleAutoRefreshFields(this.formSchema);

		// To skip callback on autoRefreshUpdatedFields reset
		if(!Object.keys(this.autoRefreshUpdatedFields).length) {
			return;
		}

		if (this.isChangeModule) {
			this.handleChangeLifecycleForAutoRefresh();
		}

		triggerMarketplaceEvent(this.formSchema.fields, this.autoRefreshUpdatedFields, this.publishMarketplaceEventOnAutoRefresh);

		this.handleClosureForAutoRefresh();

		if(Object.keys(this.autoRefreshLastUpdate).some(fieldName => fieldName.startsWith('customFields'))) {
			// customFieldsObj is used on field change to check if custom fields are updated
			set(this, 'customFieldsObj', { ...this.modelSchema.customFields });
		}

		// update TFS for non conflict fields
		for( let property in this.autoRefreshLastUpdate) {
			if(!this.autoRefreshLastUpdate[property].hasConflict) {
				this.editSuggestion(property);
			}
		}

		if (this.brExecutor) {
			// For BRs with currentEntity conditions
			run.next(() => {
				this.brExecutor.services.currentEntity = this.advancedAutoRefresh.getCurrentEntity();
				this.executeBusinessRules();
				conditionalLogger.log('[AAR]: final form state (with BR): ', this.formSchema.fields);
			});
		}
		conditionalLogger.log('[AAR]: final form state: ', this.formSchema.fields);
	}

	@action
	mandateFieldsBasedOnStatus(model) {
		this.lifecycleHandler?.mandateFieldsBasedOnStatus?.(model, this.formSchema);
		this.executeBusinessRules();
	}

	@action
  async updateModelSchema(modelSchema) {
		modelSchema = modelSchema || this.modelSchema;
		// set BR field states
		this.brExecutor?.setFieldStates(modelSchema);

		this.cannotSubmit = false;
		modelSchema.hasErrors = false;
		this.showErrors = false;
		this.resetCustomFieldsCB();

		this.args.beforeSaveCb?.()

		let changedAttributes = modelSchema.changedAttributes();

		await modelSchema
			.save()
			.then((resp) => {

				this.flashMessages.success(this.submitSuccessMessageByModule);

				this.args.toggleResponderWidget?.();

				if (this.componentReloadNeeded) {
					// Will be triggered for Tickets module after succesfull type change action.
					// for this.typeChangeConfirmActionName = 'sr_with_req_items' dont change hierarchy.
					// With new API changes, hierarchy should not change, and child tickets should be shown.
					if (
						this.typeChangeConfirmActionName &&
						(this.typeChangeConfirmActionName !== CONFIRMATION_MODAL_CONFIGS.sr_with_req_items.key) &&
						modelSchema.hierarchy !== ORPHAN_TICKET.hierarchy
					) {
						this.store.pushPayload({
							tickets: {
								id: modelSchema.id,
								hierarchy: ORPHAN_TICKET.hierarchy,
							},
						});
					}
					this.reloadBaseComponent();
					this.componentReloadNeeded = false;
				}

				this.typeChangeConfirmActionName = null;
				this.statusChangeConfirmActionName = null;

				if (this.isTicketModule) {
					this.removeDisabledOptionFromFieldChoice({modelSchema, deletedOptionAttr: 'deletedSourceValue', fieldName: 'source'});
				}

				if (this.isChangeModule) {
					// If change type is updated to available option from disabled option, after updating, disabled option should be removed from dropdown options
					this.removeDisabledOptionFromFieldChoice({modelSchema, deletedOptionAttr: 'disabledChangeTypeValue', fieldName: 'change_type'});
				}

				this.resetDataAfterUpdateSuccess();

				this.args.fieldSuggestionCB?.(false);

				this.updateSuccessful = true;

				// Track TFS acceptance metrics after successful update
				this.tfsMetrics.trackTfsAcceptanceMetrics(
					modelSchema,
					this.suggestedFields,
					this.showFieldsSuggestion,
					this.config.module
				);

				// On property update of agent, or group, there is a possibility for the agent's scope to change, there are three cases
				// 1. reload -> retain show page with updated privileges, 2. redirect -> list page (agent lost access for ticket), 3. No change in scope
				const respMeta = resp.meta;
				if(respMeta?.redirect) {
					this.args.redirectCB?.();
				} else if(respMeta?.reload) {
					this.args.reloadBaseModel?.();
				}

				let eventData = {...this.updatedCustomProperties, ...this.updatedDefaultProperties}; // merging the default fields and custom fields property upates.
				if(isMkpSupported(this.config.module) && this.args.page) {
					this.marketplaceAdapter.publishEvent({
						type: MarketplaceConstants.eventMap[this.args.page] && MarketplaceConstants.eventMap[this.args.page]['propertiesUpdated'],
						data: eventData
					});
				}

				// Change status options based on change type and previous selected status
				if (this.hasLifeCycleSupport) {
					if(changedAttributes['changeType'] || changedAttributes['status']) {
						this.lifecycleHandler.checkForDeletedStatusInLifecycle();
						this.lifecycleHandler?.updateFieldsAndStatesAfterFormSubmit(this.formSchema, modelSchema);
						this.lifecycleHandler?.lockFieldsBasedOnStatus(modelSchema, this.formSchema);
					}
				}

				// Invoked intentionally after CLC
				if (this.brExecutor) {
					this.brExecutor.services.currentEntity = deepCloneNestedObject(this.modelSchema);
					this.executeBusinessRules();
				}

				this.updatedCustomProperties = {};
				this.args.afterSubmitCallback?.({ changedAttributes });
			})
			.catch((errorResponse) => {
				this.propertyForm.checkAndResetStatus(this.modelSchema, this.modelSchema.status);
				return handleTicketFormSubmitFailure({
					flashMessages: this.flashMessages,
					intl: this.intl,errorResponse,
					statusName: this.modelSchema[this.args.statusNameAttr || 'statusName']?.toLowerCase(),
					formFieldsHash: this.moduleFieldsService[`${this.config.module}FormFieldHash`],
					closureRuleNavigation: this.args.closureRuleNavigation,
					moduleName: this.config.module,
					changeLifecycleNavigation: this.args.changeLifecycleNavigation,
					dynamicNFSFields: this.moduleService?.dynamicNFSFields?.fields
				});
			});
	}

	@(task(function* formSubmit(modelSchema) {
		this.setValidations();

		let { validations } = yield modelSchema.validate();

		// Dynamic non model schema fields valid ?
		this.propertyForm.areDynamicNonModelSchemaFieldsValid = true;
		let nonModelSchemaData;
		if (this.shouldValidatePlanningFields) {
			// Since planning fields wont live on model schema, prepare a lightweight data source for BR validation purpose
			nonModelSchemaData = {
				...this.store.peekAll(MODULE_PLANNING_FIELD_KEY[this.config.module]).reduce((obj, field) => {
					// Explicit checking for value presence, as opening the planning field
					// for edit also simply creates a data store record and that is not required
					if (field[`${this.config.module}Id`] === this.modelSchema.displayId && field.description) {
						obj[field.name] = true;
					}
					return obj;
				}, {}),
				...(this.isChangeModule && { 'changeWindowId': isPresent(this.modelSchema.changeWindowId) }),
				// Add solution fields validation for problem module
				...(this.isProblemModule && this.modelSchema.articles ?
					this.modelSchema.articles.reduce((obj, article) => {
						const brFieldName = ARTICLE_TYPE_TO_BR_FIELD[article.articleType];
						if (brFieldName) obj[brFieldName] = true;
						return obj;
					}, {}) : {})
			};
		} else if(this.isTicketModule) {
			nonModelSchemaData = modelSchema;
		}

		if(nonModelSchemaData) {
			this.validateDynamicNFSFields(nonModelSchemaData);
		}

		if ((modelSchema.hasDirtyAttributes || this.hasDirtyChanges)
			&& validations.isValid
			&& this.propertyForm.areDynamicNonModelSchemaFieldsValid) {

			// has BR Exceptions
			if (this.brExecutor?.executeValidationRules(modelSchema)) {
				modelSchema.hasErrors = true;
				return false;
			}

			if (this.config.module === 'ticket') {
				// If confirmations are applicable, do not proceed with update.
				if(this.handleConfirmationConfigs(modelSchema)){
					return false;
				}
			}

			// After all cases pass, do the updation of the model.
			this.updatedDefaultProperties = this.marketplaceEventApi.preparePropertyUpdates(modelSchema, this.departmentIdNameMap);

			if (this.isChangeModule) {
				// Fetch CLc data for current change type and keep it ready since it will after form update
				if (this.hasLifeCycleSupport) {
					// Dont fetch lifecycle data if change type is null.
					if (modelSchema.changeType) {
						this.canReExecuteLifecycle = false;
						this.lifecycleHandler?.getLifecycleDataByChangeType(modelSchema, this.args.onLifecycleDataUpdate);
					}
				}
				yield this.args.beforeSubmitCallback?.(modelSchema);
			} else {
				yield this.updateModelSchema(modelSchema);
			}
		} else {
			this.onValidationFailure();
		}
	}).drop())
	formSubmit;

	@(task(function* () {
		let resp = yield this.modelSchema.getFSAttributes();
		if (resp.show_predicted) {
			this.showFieldsSuggestion = resp.show_predicted;
			const formattedFields = {
				...resp.fields,  // defualt fields for both v1/v2
			};

			if (this.isTFSv2 && resp.custom_fields) {
				// Add custom fields with the "customFields." prefix
				for (const [key, value] of Object.entries(resp.custom_fields)) {
					formattedFields[`${CUSTOM_FIELDS_PREFIX}${key}`] = value;
				}
			}
			this.suggestedFields = formattedFields;
			this.togglePredictionState = true;

			if ("toggle_prediction" in resp) {
				this.togglePredictionState = resp.toggle_prediction;
			}
			this.setModelWithSuggestedFields = this.togglePredictionState;
		} else {
			this.suggestedFields = {};
		}
	}).drop()) fetchSuggestedFields;

	setValidations() {
		let validationsJSON = populateValidations(this.formSchema.fields, {
			camelize: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
			disableCamelizeForCustomFields: true,
			validationOptions: {
				numberField: {
					gte: -9223372036854775808,
					lte: 9223372036854775807,
					integer: true,
				}
			}
		});

		// Unset all child fields of all parent section fields, those do not belong to the selected value
		// Set validations only for visible section fields, unset for others
		let { invalidSectionFields, validationsJson } = processSectionFieldsValidation(
			validationsJSON,
			this.modelSchema,
			this.moduleFieldsService[`${this.config.module}FormFields`]
		);

		validationsJSON = validationsJson;

		const tagsAdditionalValidation = validator('custom-array-length-validator', { attributeName: 'tags', eleMinLength: 1, eleMaxLength: 50 });
		let tagsValidation = validationsJSON.tags;
		if(tagsValidation) {
			!Array.isArray(tagsValidation) && (tagsValidation = [tagsValidation]);
			tagsValidation.push(tagsAdditionalValidation);
			validationsJSON.tags = tagsValidation;
		} else {
			validationsJSON.tags = tagsAdditionalValidation;
		}

		validationsJSON = processNestedFieldValidations(validationsJSON, this.modelSchema, this.formSchema.fields, {
			camelize: true,
			disableCamelizeForCustomFields: true
		});

		if (this.isChangeModule || this.currentAccount.hasFeature('workload_management')) {
			let planningFields = this.formSchema.fields.filter(field => PLANNING_FIELDS.includes(field.name));
			planningFields.forEach(field => {
				let fieldName = camelize(field.name);
				if (isPresent(validationsJSON[fieldName])) {
					validationsJSON[fieldName] = [validationsJSON[fieldName]];
				} else {
					validationsJSON[fieldName] = [];
				}

				let dateValuesFilled = isPresent(this.modelSchema.plannedStartDate) && isPresent(this.modelSchema.plannedEndDate);
				if (PLANNING_DATE_FIELDS.includes(field.name) && dateValuesFilled) {
					if (fieldName === 'plannedStartDate') {
						validationsJSON[fieldName].push(validator('iso-date', {
							before: this.modelSchema.plannedEndDate,
							precision: 'time'
						}))
					} else if (fieldName === 'plannedEndDate') {
						validationsJSON[fieldName].push(validator('iso-date', {
							after: this.modelSchema.plannedStartDate,
							precision: 'time'
						}))
					}
				}

				if (fieldName === 'plannedEffort') {
					validationsJSON[fieldName].push(validator('format', {
						regex: PLANNED_EFFORT_REGEX,
						messageKey: 'fs.common.invalid_effort_format',
						allowBlank: true,
					}))
					validationsJSON[fieldName] = validationsJSON[fieldName].flat();
				}
			});

			const plannedDateFields = planningFields.filter(field => PLANNING_DATE_FIELDS.includes(field.name));
			const hasBothDateFields = plannedDateFields.length == 2;

			// Adds presence validation for planned_start_date field, when planned_end_date value is present (in parity with legacy)
			const noEmptyStartDateWithEndDate = this.isChangeModule || this.isReleaseModule;

			if (noEmptyStartDateWithEndDate && hasBothDateFields) {
				if (isPresent(this.modelSchema.plannedEndDate)) {
					validationsJSON['plannedStartDate'].push(validator('presence', {
						messageKey: 'fs.validation.start_date_required',
						presence: true
					}))
				}
			}
		}

		let Validations = buildValidations(validationsJSON);

		this.modelSchema.reopen(Validations);
		run.next(() => {
			this.notifyValidationsChange();
		})
		this.invalidSectionFields = invalidSectionFields;
	}

	onValidationFailure() {
		this.cannotSubmit = true;
		this.modelSchema.hasErrors = true;
		this.showErrors = true;
		const invalidDynamicNFSFields = this.moduleService?.dynamicNFSFields?.inValidFields; // BR related
		const areDynamicNFSFieldsValid = this.propertyForm.areDynamicNonModelSchemaFieldsValid;

		run.next(() => {
			//1. To expand property section if its in collapsed state and highlight error fields
			let section = document.querySelector('.tcpr-prop-section');
			let propertyAccordionExpanded = section?.querySelector('.ui-accordion-item-expanded');
			let propertyAccordionBtn = section?.querySelector('button.ui-accordion-header-trigger');
			!propertyAccordionExpanded && propertyAccordionBtn?.click();
			const propFormFirstErrorField = this.scrollTarget?.querySelector('.properties-body .form-field--has-errors');

			if (this.isChangeModule) {
				// 1.1 Auto scroll to prop form first error field until present
				if (propFormFirstErrorField) {
					propFormFirstErrorField?.scrollIntoView();
				} else {
					if (areDynamicNFSFieldsValid) return;

					// 1.2 Then, scroll to maintenance window field if invalid
					const isMwInvalid = invalidDynamicNFSFields.some(({ stateType }) => stateType === 'maintenance-window');

					// Return immediately, if valid
					if (!isMwInvalid) return;

					// Handle
					this.cannotSubmit = false; // Force retain Update btn in enabled state
					this.handleMaintenanceWindowFieldValidationError();
				}

				return;
			}

			propFormFirstErrorField?.scrollIntoView();
		});

		// 2. On Update btn click, auto-switch to error tab & highlight field error if applicable
		if (!areDynamicNFSFieldsValid) {
			this.cannotSubmit = false; // Force retain Update btn in enabled state

			if(this.shouldValidatePlanningFields) {
				const isAnyPfInvalid = invalidDynamicNFSFields?.some(({ stateType }) => stateType === MODULE_PLANNING_FIELD_KEY[this.config.module]);
				const isAnySfInvalid = this.isProblemModule && invalidDynamicNFSFields?.some(({ stateType }) => stateType === MODULE_SOLUTION_FIELD_KEY[this.config.module]);
				if(isAnyPfInvalid) {
					this.loadErrorTabOnValidationFailure('details', 'planning-field');
				} else if(isAnySfInvalid) {
					this.loadErrorTabOnValidationFailure('details', 'solution-type-container');
				}
			} else if(this.isTicketModule) {
				const resolutionNotesInvalid = invalidDynamicNFSFields?.some(({ stateType }) => stateType === 'resolution-notes');
				if (resolutionNotesInvalid) {
					this.loadErrorTabOnValidationFailure('resolution_notes', 'resolution-summary');
				}
			}
		}
	}

	// Handling the 2 UI modes of Maintenance window appropriately
	// 		MW --> present as a separate accordion beneath summary card or inside summary card itself
	handleMaintenanceWindowFieldValidationError() {
		this.cannotSubmit = false;
		const mwFieldEl = document.querySelector('.maintenance-window-container');

		const mwFieldParentEl = mwFieldEl.parentNode;
		const isWidgetMode = mwFieldParentEl.classList.contains('maintenance-window-widget');

		// 1. If present as widget, open the accordion if closed & auto scroll to it.
		if (isWidgetMode) {
			let mwAccordionExpanded = mwFieldParentEl?.querySelector('.ui-accordion-item-expanded');
			let mwAccordionBtn = mwFieldParentEl?.querySelector('button.ui-accordion-header-trigger');

			!mwAccordionExpanded && mwAccordionBtn?.click();
			mwFieldEl?.scrollIntoView({ block: 'start' });
		}
		// 2. Present inside summary card, so scroll to it directly
		else {
			mwFieldEl?.scrollIntoView({ block: 'end' });
		}
	}

	loadErrorTabOnValidationFailure(tabName, fieldClassName) {
		const afterAction = () => run.later(() => handleScrollToInvalidNFSField(`.${fieldClassName}`), 1000);
		this.args.switchTab?.(tabName, afterAction);
	}

	resetCustomFieldsCB() {
		if (this.hasDirtyChanges) {
			set(this.modelSchema, 'customFields', { ...this.modelSchema.customFields });
		}
	}

	resetDataAfterUpdateSuccess() {
		this.hasDirtyChanges = false;
		this.modelSchema.hasCustomFieldDirtyChanges = this.hasDirtyChanges;
		// argument true is used to skip the reset of advanced auto-refresh termination, which happens on few special scenarios such as ticket type change
		this.advancedAutoRefresh.resetUpdates(true);
		set(this, 'customFieldsObj', { ...this.modelSchema.customFields });
	}

	checkAndClearAgent(model, groupId, agentId) {
		const agent = this.store.peekRecord('agent', agentId);
		const isAgentInGroup = agent && agent.memberOf?.includes(groupId);
		// Note: Dont reset responderId during first render of property form.
		if (!isAgentInGroup
				&& (model.changedAttributes()?.['groupId'] || model.changedAttributes()?.['responderId'] || model.changedAttributes()?.['agentId'])
				&& !this.hasAgentGroupConflict) {
			model.responderId = null
		}
	}

	// Returns Boolean - if responder is deleted or does not belong to current group of ticket.
	invalidAgentMapping(responderValue, groupValue) {
		let agent = this.store.peekRecord('agent', responderValue);
		return !agent?.memberOf?.includes(groupValue) || agent.deleted;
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
						if(_field.isNested) {
							// skip child fields and allow only parent nested field
							if(_field.isNestedField) {
								set(_field, 'required', _field.requiredForClosure);
								parseFieldsRecursive(_field.fields, (_field) => set(_field, 'required', _field.requiredForClosure));
							}
						} else {
							set(_field, 'required', _field.requiredForClosure);
						}
					}
				} else {
					set(_field, 'required', _field.requiredForClosure);
				}
			}
		};
		parseFieldsRecursive(this.formSchema.fields, setClosureReqdValueCallback);
	}

	transformFieldKey(key, transformFunc) {
		/*
			Custom fields are not camelized/decamelized becuase of two reasons:
			1. adding CUSTOM_FIELDS_PREFIX keeps it inline with values in Ember Data
			2. Camelizing and then decamelizing same string doesn't return original string.
				Let's say we have a field name as 'custom_dropdown_1'.
				const x = camelize('custom_dropdown_1'); // x becomes 'customDropdown1'
				const y = decamelize(x); // y becomes 'custom_dropdown1'
		*/
		const isCustomField = key.startsWith(CUSTOM_FIELDS_PREFIX);
		return isCustomField ? key : transformFunc(key);
	}

	populateModelWithSuggestedFields() {
		// for populating suggested fields, its respective model attr value should be the default value
		let oldValueOfSuggestedFields = {};
		for (var [key, value] of Object.entries(this.suggestedFields)) {
			const isCustomField = key.startsWith(CUSTOM_FIELDS_PREFIX);
			key = this.transformFieldKey(key, camelize);
			if (isCustomField && !oldValueOfSuggestedFields.customFields) {
				oldValueOfSuggestedFields.customFields = {}
			}

			// some suggested field might have another field as dependent, need to collect dependent field values also [eg.: groupId and agentId]
			if (key in this.dependentFieldForSuggestedFields) {
				let dependentFieldName = this.dependentFieldForSuggestedFields[key];

				set(oldValueOfSuggestedFields, dependentFieldName, this.modelSchema[dependentFieldName]);
			}

			const formField = this.formSchemaHash[this.transformFieldKey(key, decamelize)];
			let isFreddySuggestedIsInChoices = formField && A(formField.getChoices).find(option => option.id == value || option.value == value);

			if (['subCategory', 'itemCategory'].includes(key)) {
				isFreddySuggestedIsInChoices = this.validateCategorySubFields(key, value);
			}

			// When a field value is suggested by freddy, should apply it only if the field has default value set to it
			const modelSchemaValue = this.isTfsCustomFieldEnabled ? get(this.modelSchema, key) : this.modelSchema[key];
			if (modelSchemaValue == null) {
				// 1. Fields for which default value is considered null [eg.: groupId, category, subCategory, itemCategory, custom fields]
				set(oldValueOfSuggestedFields, key, modelSchemaValue)
				// set value in form only when TFS toggle is enabled
				if (isFreddySuggestedIsInChoices) {
					this.togglePredictionState && set(this.modelSchema, key, value);
					this.suggestionsAcceptedList.add(key);
				}
			} else {
				// 2. Default fields for which are non null attributes, for which default value is considered first option on the dropdown [eg.: priority, impact, urgency]
				let defaultValue = this.nonNullDefaultFieldValuesHash[key];
				if (defaultValue && modelSchemaValue == defaultValue && modelSchemaValue != value) {
					set(oldValueOfSuggestedFields, key, modelSchemaValue)
					// set value in form only when TFS toggle is enabled
					if (isFreddySuggestedIsInChoices) {
						this.togglePredictionState && set(this.modelSchema, key, value);
						this.suggestionsAcceptedList.add(key);
					}
				}
			}
		}

		if (this.togglePredictionState) {
			parseFieldsRecursive(this.formSchema.fields, this.addSuggestedFieldsToForm);
			this.oldSuggestedFieldsValues = oldValueOfSuggestedFields;
		}
	}

	/**
	 * Function to validate the sub-fields of a category based on the hierarchy options
	 * It checks if the suggested value for a sub-category or item-category is valid based on its parent field.
	 * @param {string} key - The key of the field to validate (either 'subCategory' or 'itemCategory').
	 * @param {any} value - The value to validate for the specified field.
	 * @returns {boolean} - Returns true if the value is valid based on the parent-child hierarchy, false otherwise.
	 */
	validateCategorySubFields(key, value) {
		const schema = this.formSchemaHash;

		const getValidChoice = (parentKey, subParentKey, childKey, childValue) => {
			const parentField = schema[this.transformFieldKey(parentKey, decamelize)];
			const parentFieldValue = this.isTfsCustomFieldEnabled ? get(this.modelSchema, parentKey) : this.modelSchema[parentKey];
			const childField = schema[this.transformFieldKey(childKey, decamelize)];

			if (!parentField || !childField || !parentFieldValue) return false;
			const parentOption = parentField.getChoices?.find(opt => opt.value === parentFieldValue);
			let filteringOption = parentOption;

			if (subParentKey) {
				const subParentField = schema[this.transformFieldKey(subParentKey, decamelize)];
				const subParentFieldValue = this.suggestedFields['sub_category'];

				if (!subParentField || !subParentFieldValue) return false;

				// NOTE: If there are duplicate entries in subParentOptions, this may cause issues such as selecting the wrong option or unexpected behavior.
				// To prevent issues, we should filter subOptions based on parentOption dependentIds
				const subParentOptions = subParentField.getChoices?.filter(opt => parentOption?.dependentIds?.choice?.includes(opt.id));
				filteringOption = subParentOptions.find(choice => choice.value === subParentFieldValue);
			}

			// Filter the valid choices for the child field based on the dependent options of the relevant choice
			const validChoices = childField.getChoices?.filter(choice => filteringOption?.dependentIds?.choice?.includes(choice.id));
			return validChoices.find(choice => choice.value === childValue);
		};

		if (key === 'subCategory') {
			return getValidChoice('category', null, key, value);
		}

		if (key === 'itemCategory') {
			return getValidChoice('category', 'subCategory', key, value);
		}
	}

	/**
	 * Method to create the data set for listing the Freddy suggestions for Popover
	 */
	prepareFreddySuggestedFields() {
		this.suggestionsAcceptedList.forEach(item => {
			const decamelizedItem = this.transformFieldKey(item, decamelize);
			const fieldModel = this.formSchemaHash[decamelizedItem];
			// Check whether the field is already existing in the data set
			const fieldIndex = this.freddySuggestedFields.findIndex(field => field.fieldLabel === fieldModel.label);
			// suggestedFieldValue: Suggested value of the suggested field - can be retrived from modelSchema property based on id/value
			let suggestedFieldValue = fieldModel?.getChoices.find((fieldOptions) => {
				return fieldOptions.id == this.suggestedFields[decamelizedItem] || fieldOptions.value == this.suggestedFields[decamelizedItem];
			});

			if (fieldIndex === -1 && !fieldModel.hidden) {
				// defaultFieldValue: Actual value of the suggested field - can be retrived from oldSuggestedFieldsValues property based on id/value
				let defaultFieldValue = fieldModel?.getChoices.find((fieldOptions) => {
					return fieldOptions.id === this.oldSuggestedFieldsValues[item]?.toString() || fieldOptions.value === this.oldSuggestedFieldsValues[item]
				});
				this.freddySuggestedFields.pushObject({
					fieldLabel: fieldModel.label,
					name: fieldModel.name,
					defaultFieldValue: defaultFieldValue || {id: '', value: '--'},
					suggestedFieldValue,
					isPriorityField: item === 'priority'
				})
			}
			if (fieldModel.hidden && fieldIndex >= 0) {
				this.freddySuggestedFields.removeAt(fieldIndex);
				if (this.modelSchema[item] == suggestedFieldValue?.value) set(this.modelSchema, item, this.oldSuggestedFieldsValues[item])
			}
		})
	}

	/**
	 * Updates the model schema based on suggested fields and their corresponding choices.
	 */
	updateModelWithSuggestedFields() {
		for (let [key, value] of Object.entries(this.suggestedFields)) {
			const camelizedProperty = this.transformFieldKey(key, camelize);
			const formField = this.formSchemaHash[key];
			// Check whether Freddy's suggestion is valid (exists in the field choices)
			let isFreddySuggestedIsInChoices = formField && A(formField.getChoices).find(option => option.id == value || option.value == value);
			const fieldIndex = this.freddySuggestedFields.findIndex(field => field.fieldLabel === formField?.label);

			if (['subCategory', 'itemCategory'].includes(camelizedProperty)) {
				isFreddySuggestedIsInChoices = this.validateCategorySubFields(camelizedProperty, value);
			}

			if (!isFreddySuggestedIsInChoices || formField.hidden) {
				// If Freddy's suggestion is invalid, delete the field from suggestionsAcceptedList and remove from freddySuggestedFields list
				this.suggestionsAcceptedList.delete(camelizedProperty);
				fieldIndex >= 0 && this.freddySuggestedFields.removeAt(fieldIndex);
				// If current model value equals the suggested value, reset to the old value
				if (this.modelSchema[camelizedProperty] == value && (camelizedProperty in this.oldSuggestedFieldsValues)) {
					set(this.modelSchema, camelizedProperty, this.oldSuggestedFieldsValues[camelizedProperty])
				}
			} else {
				const modelSchemaValue = this.isTfsCustomFieldEnabled ? get(this.modelSchema, camelizedProperty) : this.modelSchema[camelizedProperty];
				// Default fields for which are non null attributes, for which default value is considered first option on the dropdown [eg.: priority, impact, urgency]
				let defaultValue = this.nonNullDefaultFieldValuesHash[camelizedProperty];

				// Determine if the model should be updated:
				// - Field is not hidden
				// - Model value is null OR (model value is default and different from suggested value)
				if (!formField.hidden && (modelSchemaValue == null || (defaultValue && modelSchemaValue == defaultValue && modelSchemaValue != value))) {
					this.suggestionsAcceptedList.add(camelizedProperty);
					// Update model value if required and field isn't already in Freddy's suggestion list
					this.setModelWithSuggestedFields && fieldIndex === -1 && set(this.modelSchema, camelizedProperty, value)
				}
				this.prepareFreddySuggestedFields();
			}
		}

		parseFieldsRecursive(this.formSchema.fields, this.addSuggestedFieldsToForm);
	}

	setUpdateButtonAttributes() {
		// Dynamically add "data-freddy-field-suggest" custom attribute if the freddy suggestions are enabled;
		if (this.shouldShowToggleSwitch) {
			let propFormSubmitEl = document.querySelector('.property-update-btn');
			const attributeValue = this.togglePredictionState ? 'enabled' : 'disabled';
			propFormSubmitEl.setAttribute('data-freddy-field-suggest', attributeValue);
		}
	}

	setCardPosition(overlayAttribute) {
		const rightDelta = 10;
		const leftDelta = 105;
		let triggerElement = overlayAttribute.instance.reference;
		let popperContent = overlayAttribute.instance.popper;
		const {top, left, right, width} = triggerElement.getBoundingClientRect();
		popperContent.style.position = 'fixed';
		if (this.isRtl) {
			popperContent.style.left = `${right + rightDelta}px`;
		} else {
			popperContent.style.left = `${left - width - leftDelta}px`;
		}
		popperContent.style.top = `${top}px`;
	}

	@action
	addSuggestedFieldsToForm(field) {
		const fieldName = this.transformFieldKey(field.name, camelize);
		if (this.suggestionsAcceptedList.has(fieldName) && !(field.tfsSuggestedField)) {
			set(field, 'tfsSuggestedField', true)
		} else if (field.tfsSuggestedField && !this.suggestionsAcceptedList.has(fieldName)) {
			set(field, 'tfsSuggestedField', false)
		}
	}

	@action
	removeSuggestion(property) {
		parseFieldsRecursive(this.formSchema.fields, (_field) => {
			if (camelize(_field.name) === property) {
				set(_field, 'tfsSuggestedField', false);
			}
		});
	}

	@action
	toggleFreddySuggestionPopOver() {
		this.showFreddySuggestionPopOver = !this.showFreddySuggestionPopOver;
	}

	resetSuggestedFields() {
		for (var [key, value] of Object.entries(this.oldSuggestedFieldsValues)) {
			this.formFieldUpdate(this.modelSchema, key, value);
		}
		this.oldSuggestedFieldsValues = {};
		this.suggestionsAcceptedList.clear();
	}

	initCtrlEnterService() {
		this.ctrlEnterService.initialize({
			container: `.${this.config.module}-property-form`,
			submitBtnSelector: '.property-update-btn-container button[type="submit"]'
		});
	}

	@action
	notifyValidationsChange() {
		set(this.formSchema.formOptions, 'reApplyValidations', !this.formSchema.formOptions.reApplyValidations);
	}

	initBusinessRules() {
		this.modelSchema.isBRExecuted = false;
		const prefix = customFieldNamePrefix[this.config.module];

		let brUrlBuilderParams = {
			moduleType: this.config.module,
			cfNamePrefix: prefix ? prefix.formSchema : '',
			formType: 'edit_form',
			itemId: null,
			reqId: '',
			reqForId: '',
			userType: this.showCustomerFields ? 'requester' : null
		};

		let url = BUSINESS_RULES_URL({
			moduleType: brUrlBuilderParams.moduleType,
			cfNamePrefix: brUrlBuilderParams.cfNamePrefix,
			formType: brUrlBuilderParams.formType,
			itemId: brUrlBuilderParams.itemId,
			reqId: brUrlBuilderParams.reqId,
			reqForId: brUrlBuilderParams.reqForId,
			userType: brUrlBuilderParams.userType,
			moduleId: this.modelSchema.displayId,
			workspaceId: this.modelSchema.workspaceId || GLOBAL_WORKSPACE_DISPLAY_ID
		});

		this.fetch.request(url).then((res) => {
			/**
			 * When conditions are a mixture of Entity Form and Move Entity form, mixture of actions is also possible.
			 * Since Move entity form has the same field names as that of entity form, normalize the rules to prevent move form actions to act here.
			 *
			 * For eg: The below rule is valid.
			 * Conditions: TicketForm.Status is Open || MoveTicketForm.Workspace includes [IT]
			 * Action: Mandate Agent(TicketForm), Mandate Agent(MoveTicketForm)
			 */
			if (this.hasMoveV2Enabled) {
				res.business_rules = normalizeResponse(res);
			}
			if (!res.business_rules.length) {
				set(this.modelSchema, 'isBRExecuted', true);
				this.args.afterBRExecute?.();
				return;
			}

			const services = {
				intl: this.intl,
				currentUserData: res?.user || {},
				flashMessages: this.flashMessages,
				moduleService: this.moduleService,
				moduleFields: this.moduleFieldsService,
				currentAccount: this.currentAccount,
				currentUser: this.currentUser,
				currentEntity: deepCloneNestedObject(this.modelSchema),
				agentsGroups: this.agentsGroupsService,
				locationsService: this.locationsService,
				workspaces: this.workspaces,
				workspaceData: res?.workspace || {}
			},
				moduleConfig = {
					module: this.config.module,
					isBrEditForm: true,
					prefix,
					onModelPropertyUpdate: this.onModelPropertyUpdateFromBR
				},
				brConfig = { business_rules: res.business_rules, services };

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);

			this.modelSchema.business_rules = { data: res.business_rules, services };
			this.modelSchema.brFieldStates = this.brExecutor.nonFormSchemaFields;
			this.modelSchema.brExecutor = this.brExecutor;
			this.modelSchema.brExecutor.formSchema = this.formSchema; // used this inside edit form to call properties BR
			this.brExecutor.setFieldActions(this.formSchema, this.fieldActions);
			this.fetchServiceRequestItemsAndExecuteBusinessRules();
			// used to ignore draft changes in custom fields while setting currentEntity on model update through auto refresh
			this.advancedAutoRefresh.setCurrentEntityCustomFields(this.modelSchema.customFields);
		});
	}

	/**
		* Fetches dependent service request items if business rule conditions contain requested_catalog_items, and then
		* executes the associated business rules (scenario: SR display and current tab isn't "details")
	*/
	async fetchServiceRequestItemsAndExecuteBusinessRules() {
		if (this.modelSchema.isServiceRequest &&
			this.args.reqItemsCount !== this.modelSchema.requestedItems.length) {

			const hasBusinessRuleWithRequestedItems = this.brExecutor.rules.some(rule => {
				const conditions = rule.condition_data.all || rule.condition_data.any || [];
				return conditions.some(condition => condition.name === "requested_catalog_items");
			});

			if (hasBusinessRuleWithRequestedItems) {
				await this.store.query('requested-item', { ticket_id: this.modelSchema.id });
			}
		}

		this.executeBusinessRules();
		set(this.modelSchema, 'isBRExecuted', true);
	}

	executeBusinessRules(trigger, resetFieldStates) {
		this.brExecutor?.execute(this.formSchema, this.modelSchema, trigger, resetFieldStates, this.args.setWorkspaceFieldBrState);
		this.validateStatusFieldChoices();
		this.args.afterBRExecute?.();

		// revalidate the ticket field suggestions after the execution of business rules
		if (this.togglePredictionState && this.shouldShowToggleSwitch) {
			this.getSchemaLookupHash();
			this.updateModelWithSuggestedFields();
		}
	}

	validateDynamicNFSFields(nonModelSchemaData = this.modelSchema) {
		this.propertyForm.areDynamicNonModelSchemaFieldsValid = this.moduleService?.dynamicNFSFields?.areDynamicNFSFieldsValid(nonModelSchemaData);
	}

	validateStatusFieldChoices() {
		const defaultChoices = this.moduleFieldsService.ticketFormFieldHash?.status?.choices || [];
		const validChoices = this.formSchemaHash.status?.getChoices || [];
		const validChoiceIDs = validChoices.map(e => +e.id);
		const invalidChoices = defaultChoices.filter((choice) => {
			return !validChoiceIDs.includes(+choice.id);
		});
		this.propertyForm.brExcludedStatusFieldChoices = invalidChoices;
	}

	publishMarketplaceEvent(model, property, value) {
		let oldValue = get(model, property);
		if (oldValue !== value) {
			let eventName = property.startsWith(CUSTOM_FIELDS_PREFIX) ? MarketplaceConstants.CUSTOM_FIELDS_EVENT_NAME : property;
			if (eventName in MarketplaceConstants.eventMap[this.args.page]) { // if event is a valid event
				let eventData = this.marketplaceEventApi.prepareEventData( property, value, oldValue, this.formSchemaHash, this.customMultiSelectNameIdMap);
				this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page][eventName], data: eventData });
				if (property.startsWith(CUSTOM_FIELDS_PREFIX)) { // if property is a custom field, need to capture custom field property change for propertiesUpdated event
					this.updatedCustomProperties[property.slice(CUSTOM_FIELDS_PREFIX.length)] = { 'name': '', 'value': eventData[Object.keys(eventData)[0]]?.new };
				}
			}
		}
	}

	/**
	 * Special handling for triggering marketplace events when fields get updated through autorefresh
	 */
	@action
	publishMarketplaceEventOnAutoRefresh(property, oldValue, value) {
		if (isMkpSupported(this.config.module)) {
			const isCustomField = property.startsWith(CUSTOM_FIELDS_PREFIX);
			const eventName = isCustomField ? MarketplaceConstants.CUSTOM_FIELDS_EVENT_NAME : property;
			if (eventName in MarketplaceConstants.eventMap[this.args.page]) {
				const eventData = this.marketplaceEventApi.prepareEventData(property, value, oldValue, this.formSchemaHash, this.customMultiSelectNameIdMap);
				if (isCustomField) {
					const fieldLabel = this.formSchemaHash[property]?.label;
					if (eventData[fieldLabel]?.old == eventData[fieldLabel]?.new) return;
				} else if (eventData.old == eventData.new) return;
				this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page][eventName], data: eventData });
			}
		}
	}

	initLifecycle() {
		const moduleConfig = {
			module: this.config.module,
			prefix: customFieldNamePrefix[this.config.module],
			page: this.args.page
		};
		let lifecycleConfig = {
			services: {
				intl: this.intl,
				store: this.store,
				fetch: this.fetch,
				currentUser: this.currentUser,
				flashMessages: this.flashMessages,
				currentAccount: this.currentAccount,
				moduleFields: this.moduleFieldsService,
				changesService: this.changesService,
				marketplaceAdapter: this.marketplaceAdapter,
				router: this.router
			}
		};
		let dataHash = {
			lifecycleData: this.lifecycleData
		};
		this.lifecycleHandler = new LifecycleHandler(lifecycleConfig, moduleConfig, dataHash);
		this.modelSchema.lifecycleHandler = this.lifecycleHandler;
		this.executeLifecycle();
	}

	executeLifecycle() {
		this.lifecycleHandler?.execute(this.formSchema, this.modelSchema);
	}

	@action
	reExecuteLifecycle() {
		// Lifecycle should be re executed only when initial data load delay happened in module-change/details component
		// Should not get executed for type change as lifecycle execution for type change should get handled only after form submit
		if (this.canReExecuteLifecycle) {
			this.lifecycleHandler?.execute(this.formSchema, this.modelSchema, true, this.lifecycleData);
		}
	}

	@action
	async applyIncomingChange(property, label, action) {
		let isCategoryField = property === 'category';
		const incomingValue = await this.advancedAutoRefresh.applyIncomingChange(property, action, this.publishMarketplaceEventOnAutoRefresh);
		if (incomingValue) {
			// If incoming value is returned, open the preview modal and show it
			this.conflictPreviewModalParams = {
				property,
				label,
				previewText: incomingValue
			};
			this.showConflictPreviewModal = true;
		} else {
			this.closeConflictPreviewModal(true);
		}
		if (action === 'apply') {
			if (this.isChangeModule && property === 'status') {
				this.handleChangeLifecycleForAutoRefresh(property);
			}
			if (property.startsWith('customFields.')) {
				// Deleting from updated so that conflict is not shown again for these fields
				const customFieldName = property.replace('customFields.', '');
				delete this.updatedCustomProperties[customFieldName];
				const dependentFields = findChildrenFields(property, this.advancedAutoRefresh.fieldConfigs);
				dependentFields.forEach((depField) => {
					const depFieldName = depField.replace('cf_', '');
					delete this.updatedCustomProperties[depFieldName];
				});
				this.checkDirtyChangesCustomFields();
				set(this, 'customFieldsObj', { ...this.modelSchema.customFields });
			}
			if (Object.keys(this.autoRefreshUpdatedFields).length === 0 && this.brExecutor) {
				// To execute business rules for the last conflict applied
				run.next(() => {
					this.brExecutor.services.currentEntity = this.advancedAutoRefresh.getCurrentEntity();
					this.executeBusinessRules();
				});
			}
		}
		this.editSuggestion(property, isCategoryField);

		if(property === 'responderId') {
			run.next(() => this.handleAgentOptionsOnAutoRefresh());
		}
	}

	handleAgentOptionsOnAutoRefresh() {
		let model = this.modelSchema;
		let agentField = A(this.formSchema.fields).findBy('name', 'responder_id');
		let agentsList = agentField.getChoices || [];

		if(!model.responderId) return;

		agentsList = this.addAssignedAgentToAgentChoices(model.responderId, agentsList, model);

		set(agentField, 'getChoices', [...agentsList]);
	}

	@action
	editSuggestion(property, isCategoryField) {
		if(this.suggestedFields[this.transformFieldKey(property, decamelize)]) {
			let defaultValue = this.nonNullDefaultFieldValuesHash[property];

			this.oldSuggestedFieldsValues[property] = this.modelSchema[property];

			// scenario when suggestion needs to be enabled for the field
			if (!this.togglePredictionState && (this.modelSchema[property] == null || (defaultValue && this.modelSchema[property] == defaultValue))) {
				this.suggestionsAcceptedList.add(property);
				this.prepareFreddySuggestedFields();
			} else {
				// scenario when suggestion needs to be disabled for the field
				this.suggestionsAcceptedList.delete(property);
				this.freddySuggestedFields = A(this.freddySuggestedFields.filter(field => field.name !== (this.transformFieldKey(property, decamelize))));
				this.removeSuggestion(property);
			}

			// on conflict resolution flow, nested fields are applied as a whole
			if(isCategoryField) {
				let categorySubFields = ['subCategory', 'itemCategory'];

				categorySubFields.forEach(subField => {
					this.editSuggestion(subField);
				});
			}
		}
	}

	@action
	closeConflictPreviewModal(skipFocus = false) {
		this.showConflictPreviewModal = false;
		if (skipFocus !== true) focusField(this.conflictPreviewModalParams.property);
	}

	@action
	formFieldsCallback(schema) {
		// Collect non-mandate required-for-closure field names
		const getClosureFields = (_field) => {
			if (!_field.required && _field.requiredForClosure) {
				this.requiredFieldsOnClose.push(_field.name);
			}
		};
		parseFieldsRecursive(schema.fields, getClosureFields);
		const hasDeletedStatusValue = !A(this.moduleFieldsService[`${this.config.module}FormFieldHash`].status.choices).findBy('id', this.modelSchema.status);
		if (hasDeletedStatusValue) {
			set(this.modelSchema, 'status', this.moduleFieldsService[`${this.config.module}FormFieldHash`].status.choices[0].id);
		}

		if (this.isTicketModule) {
			let tagField = A(schema.fields).findBy('name', 'tags');
			this.setDisabledOptionInFieldChoice({ schema, deletedOptionAttr: 'deletedSourceValue', fieldName: 'source', fieldChoiceSrc: this.moduleFieldsService.ticketSourceAllChoices });
			tagField?.fieldOptions && set(tagField, 'fieldOptions.allowExternalAction', true);
		}

		let typeField = A(schema.fields).findBy('name', 'type');
		let typeValueIsInChoices = typeField && A(typeField.getChoices).findBy(typeField.optionValuePath, this.modelSchema.type);

		if(!typeValueIsInChoices && typeField) {
			set(this.modelSchema, 'type', typeField.getChoices[0][typeField.optionValuePath]);
		}

		let sourceField = A(schema.fields).findBy('name', 'source');
		if (this.isTicketModule && sourceField) {
			const allowedSpecialSource =
				this.isAlertTicket
					? ALERT_SOURCE_ID
					: this.modelSchema.isFirehydrantSource
						? FIREHYDRANT_SOURCE_ID
						: null;
			const updatedSourceChoices = sourceField.getChoices.filter(({ id }) =>
				![ALERT_SOURCE_ID, FIREHYDRANT_SOURCE_ID].includes(id) ||
				id === allowedSpecialSource
			);
			set(sourceField, 'getChoices', updatedSourceChoices);
		}

		if (this.currentAccount.hasFeature('department_search')) {
			let deptField = schema.fields.findBy('name', 'department_id');
			deptField.optionValuePath = 'id';
			deptField.fieldOptions.allowClear = false;
			deptField.fieldOptions.lookup_prefetch_url = URLS.DEPARTMENT_SEARCH;
		}
		this.checkAndAllowCreatableTags(schema);

		let agentField = schema.fields.findBy('name', 'responder_id');
		if (agentField) {
			set(agentField.fieldOptions, 'noMatchesMessage', this.intl.t("fs.common.no_agent_in_group"));
			if (this.canInviteAgents || this.currentAccount.hasFeature('route_iq')) {
				set(agentField.fieldOptions, 'optionsComponent', 'ui-components/dropdown/options-component/invite-team');
				if(this.currentAccount.hasFeature('route_iq')) {
					const showAgentAssignBtn = this.isTicketModule && this.currentAccount.assignmentPolicyEnabledWorkspaces.includes(this.modelSchema.workspaceId);
					set(agentField.fieldOptions, 'extra', { showAgentAssignBtn, model: { moduleName: this.config.module, entityId: this.modelSchema.id }, hideInviteAgent: !this.canInviteAgents })
				}
			}
		}

		if (this.isChangeModule) {
			// After disabling change type option, if disabled option is used in any old change, until change type is updated for that change,
			// change should have disabled change type as selected value and if lifecycle is enabled for this change type, CLC also should work as per configuration present in that version of CLC
			this.setDisabledOptionInFieldChoice({ schema, deletedOptionAttr: 'disabledChangeTypeValue', fieldName: 'change_type' })
			schema.fields.forEach((f) => {
				if (f.hint) {
					f.hint = {
						...f.hint,
						wormholeSelector: `.change-property-form [formserv-field-name="${f.disableCamelize ? f.name : camelize(f.name)}"]`,
						tooltipOptions: this.changePropertyFormTooltipOptions
					}

					this.fieldNameToHintComponentMap[f.name] = 'ui-components/form-fields/field-hint';
				}
			});
		}

		if(isMkpSupported(this.config.module) && this.args.page && !this.propertiesLoadedEventPublished) {
			this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap[this.args.page]["propertiesLoaded"], data: {} });
			this.propertiesLoadedEventPublished = true;
		}

		this.args.moduleBasedFieldConfig?.(schema);
	}

	@action
	checkAndAllowCreatableTags(schema) {
		let tagsField = schema.fields?.findBy('name', 'tags');
		if (this.currentAccount.hasTempFeature('disable_tags_create')) {
			tagsField.fieldOptions.creatable = false;
		}
	}

	@action
	onModelPropertyUpdateFromBR(model, property/*, oldValue, newValue, extras = {}*/) {
		run.next(() => {
			if (this.isChangeModule) {
				// remove/set option from BR does not trigger onFieldChange callback, hence handling it here again
				if (property !== 'groupId') { // propNameIdentifier for groupId has BR execution already, hence skipping
					this.executeBusinessRules(property);
				}
			}
		});
	}

	@action
	formFieldUpdate(model, property, value) {
		const isValueChanged = get(model, property) != value; // to compare null/ undefined values also

		value = value || null;
		if (value && DEFAULT_PROP_FIELDS.includes(property)) {
			value = parseInt(value);
		}
		this.cannotSubmit = false;

		this[`${this.config.module}FieldsUpdate`](model, property, value);
		this.advancedAutoRefresh.setChangedCustomFields(this.updatedCustomProperties);

		if (isValueChanged && property !== 'groupId' && property !== 'status') { // for group and status, it is handled separately
			this.executeBusinessRules(property);
		}
		if (isValueChanged && Object.keys(this.autoRefreshUpdatedFields).includes(property)) {
			this.advancedAutoRefresh.removeFieldFromUpdated(property);
			// can be removed once formSchema recomputation is removed on auto refresh
			run.next(() => focusField(property));
		}
	}

	@action
	setDisabledOptionInFieldChoice(params) {
		let { schema, deletedOptionAttr, fieldName, fieldChoiceSrc } = params;
		let modelKeyName = camelize(fieldName)

		let field = A(schema.fields).findBy('name', fieldName);
		let valueInChoices = field && A(field.getChoices).findBy('id', this.modelSchema[modelKeyName]);

		if (!valueInChoices) {
			this[deletedOptionAttr] = this.modelSchema[modelKeyName];

			let newModifiedFieldChoice = [];
			let moduleFieldHash = this.moduleFieldsService[`${this.config.module}FormFieldHash`];
			fieldChoiceSrc = fieldChoiceSrc || moduleFieldHash[fieldName]?.choices;
			fieldChoiceSrc?.forEach((choice) => {
				if (choice.visible || choice.id == this[deletedOptionAttr]) {
					newModifiedFieldChoice.push({ id: choice.id, value: choice.value });
				}
			});
			field && set(field, 'getChoices', newModifiedFieldChoice);
		}
	}

	@action
	removeDisabledOptionFromFieldChoice(params) {
		let { modelSchema, deletedOptionAttr, fieldName } = params;
		let modelKeyName = camelize(fieldName)

		if (this[deletedOptionAttr] && (this[deletedOptionAttr] != modelSchema[modelKeyName])) {
			let field = this.formSchema.fields.findBy('name', fieldName);
			set(field, 'getChoices', A(field.getChoices).filter(({ id }) => id != this[deletedOptionAttr]))
			this[deletedOptionAttr] = null;
		}
	}

	@action
	changeFieldsUpdate(model, property, value) {
		this.publishMarketplaceEvent(model, property, value);

		return (this.propNameIdentifier[property] || this.propNameIdentifier['default'])(model, property, value);
	}

	@action
	problemFieldsUpdate(model, property, value) {
		return (this.propNameIdentifier[property] || this.propNameIdentifier['default'])(model, property, value);
	}

	@action
	releaseFieldsUpdate(model, property, value) {
		return (this.propNameIdentifier[property] || this.propNameIdentifier['default'])(model, property, value);
	}

	@action
	ticketFieldsUpdate(model, property, value) {
		this.publishMarketplaceEvent(model, property, value);

		return (this.propNameIdentifier[property] || this.propNameIdentifier['default'])(model, property, value);
	}

	handleClosureForAutoRefresh() {
		if (this.autoRefreshLastUpdate?.status) {
			// sets required attr in field
			this.closureFieldsValidation(this.modelSchema.status);
			// sets model validation
			this.setValidations();
		}
	}

	async handleChangeLifecycleForAutoRefresh(changedField) {
		const currentEntity = this.advancedAutoRefresh.getCurrentEntity();
		let statusHasDirty = this.modelSchema.changedAttributes()?.['status'];
		let isStatusUpdated = changedField ? changedField === 'status' : Object.keys(this.autoRefreshUpdatedFields).includes('status') && !statusHasDirty;
		let draftLifecycleData = this.lifecycleHandler?.lifecycleData;
		let currentLifecycleData = this.modelSchema.stateFlowId
			? this.store.peekRecord('change-lifecycle', this.modelSchema.stateFlowId)
			: null;

		if(isStatusUpdated) {
			this.lifecycleHandler?.checkForDeletedStatusInLifecycle();
			this.lifecycleHandler?.updateFieldsAndStatesAfterFormSubmit(this.formSchema,this.modelSchema);
		}

		this.resetLifecycleDataForAutoRefresh(currentLifecycleData);
		this.lifecycleHandler?.updateStatusOptions(this.formSchema, currentEntity);
		this.lifecycleHandler?.lockFieldsBasedOnStatus(currentEntity, this.formSchema);
		this.resetLifecycleDataForAutoRefresh(draftLifecycleData);
	}

	resetLifecycleDataForAutoRefresh(lifecycleData) {
		if(this.modelSchema.changedAttributes()?.['changeType']) {
			this.lifecycleHandler.setLifeCycleData(lifecycleData);
		}
	}

	closureFieldsValidation(value) {
		if ([this.closureStatuses.resolved, this.closureStatuses.closed].includes(value)) {
			this.setRequiredForClosureFields();
		} else {
			const resetFieldReqdValueCallback = (_field) => {
				const canReset =
					this.requiredFieldsOnClose.includes(_field.name) && _field.required;
				canReset && set(_field, 'required', false);
			};
			parseFieldsRecursive(
				this.formSchema.fields,
				resetFieldReqdValueCallback
			);
		}
	}

	@action
	onStatusUpdate(value) {
		this.closureFieldsValidation(value);
		// re-triggering business rules on status change to apply requiredForClose validations on BR
		this.executeBusinessRules(null, true);
		this.setValidations();
	}

	@action
	async triggerPropertyUpdate() {
		this.updateModelSchema(this.modelSchema);
	}

	@action
	onSubmitClick(modelSchema) {
		this.formSubmit.perform(modelSchema);
	}

	@action
	handleConfirmationConfigs(modelSchema) {
		const propertyConfirmModalTriggerId = `[data-test-id='${this.config.module}-property-form-submit']`;
		if (modelSchema.changedAttributes()['type']) {
			const [fromType, toType] = modelSchema.changedAttributes()['type'];
			// SR to INC or SR to ALERT cases goes here.
			if(modelSchema.isServiceRequest) {
				if(modelSchema.isParentSrTicket && this.args.reqItemsCount) { // Ticket is a parent SR and as well has requested items in it.
					this.typeChangeConfirmActionName = this.getConfirmationConfigKey(modelSchema, true);
				} else if(this.args.reqItemsCount) { // Orphan ticket having requested items in it.
					this.typeChangeConfirmActionName = this.getConfirmationConfigKey(modelSchema, false);
				}
				// INC to SR or ALERT to SR cases goes here.
			} else if (SR_TYPES.includes(modelSchema.changedAttributes()['type'][1]) &&
				(modelSchema.isParentTicket || modelSchema.isChildTicket)) { // Tickets that is major or minor of types (INC or ALERT).
					// new behaviour, child or parent links will not be deleted
					if (
						fromType === INCIDENT && toType === SERVICE_REQUEST ||
						(fromType === MAJOR_INCIDENT &&
							(toType === INCIDENT || toType === SERVICE_REQUEST))
					) {
						this.typeChangeConfirmActionName = null;
					} else {
						this.typeChangeConfirmActionName =
							CONFIRMATION_MODAL_CONFIGS.minor_or_major_ticket.key;
					}
			} else {
				this.typeChangeConfirmActionName && (this.typeChangeConfirmActionName = null); // Reset
			}
		} else {
			this.typeChangeConfirmActionName && (this.typeChangeConfirmActionName = null); // Reset when type change is reverted back to initial state.
		}
		if(modelSchema.changedAttributes()['status'] && !modelSchema.changedAttributes()['type']) { // Skip status change if type is also changed.
			if(modelSchema.isParentTicket &&
				this.closureStatuses.closed === modelSchema.status &&
				this.showCloseAlert) { // trying to close a parent ticket.
				this.statusChangeConfirmActionName = 'close';
			} else {
				this.statusChangeConfirmActionName && (this.statusChangeConfirmActionName = null); // Reset
			}
		} else {
			this.statusChangeConfirmActionName && (this.statusChangeConfirmActionName = null); // Reset when status change is reverted back to initial state.
		}
		if (this.typeChangeConfirmActionName) { // type change matched
			this.args.toggleShowActionConfirmation?.(this.typeChangeConfirmActionName, propertyConfirmModalTriggerId);
			return true;
		} else if (this.statusChangeConfirmActionName) { // status change matched
			this.args.toggleShowActionConfirmation?.(this.statusChangeConfirmActionName, propertyConfirmModalTriggerId);
			return true;
		} else {
			return false;
		}
	}

	getConfirmationConfigKey(modelSchema, hasChildItems) {
		let key;
		// SR being converted to Inc case.
		// With parent_child_ticket_enhancements feature, child items won't be deleted. Show the normal confirmation modal.
		// Behaviour change https://confluence.freshworks.com/pages/viewpage.action?spaceKey=FRES&title=Parent-Child+ticketing Item 20
		if(modelSchema.changedAttributes()['type'][1] === INCIDENT) {
			key = (
				CONFIRMATION_MODAL_CONFIGS.sr_with_req_items
			).key;
		} else {
			// SR being converted to Alert case.
			key = (hasChildItems ? CONFIRMATION_MODAL_CONFIGS.parent_sr_with_req_items_alert : CONFIRMATION_MODAL_CONFIGS.sr_with_req_items_alert).key;
		}
		return key;
	}

	@action
	registerStickyListener(elem) {
		this.stickyTarget = elem;
		this.scrollTarget = document.querySelector('.tcpr-widgets');
		const { onEnter, onExit } = this.inViewport.watchElement(elem, {
			scrollableArea: '.tcpr-widgets',
		});
		onEnter(this.makeTargetRenderInPlace);
		onExit(this.makeTargetSticky);
		/*
			after clicking on submit button, focus is jumping to form elem and scroll happening,
			so when form get focus manually moving focus back to submit button.
		*/
		this.propFormEl = document.querySelector(`.${this.config.module}-property-form form`);
		this.propFormEl?.addEventListener?.('focus', this.focusSubmitBtn);
		this.setUpdateButtonAttributes();
	}

	@action
	focusSubmitBtn(ev) {
		ev.preventDefault();
		ev.stopPropagation();

		let propFormSubmitEl = document.querySelector('.property-update-btn');
		//For Safari browser, focus event on submit btn don't have related target element
		if (ev.relatedTarget === propFormSubmitEl || (BrowserUtils.isCurrentBrowser('Safari') && !ev.relatedTarget)) {
			propFormSubmitEl.focus();
		}
	}

	@action
	makeTargetRenderInPlace() {
		this.submitBtnRenderInPlace = true;
	}

	@action
	makeTargetSticky() {
		// didMoveOutsideView means when property form submit btn scrolls out of sidebar viewport when content below property form is bigger
		const didMoveOutsideView = ((this.scrollTarget.scrollTop + this.scrollTarget.protoOverriddenCumulativeOffset().top) > this.stickyTarget.protoOverriddenCumulativeOffset().top)
		if(didMoveOutsideView) {
			this.makeTargetRenderInPlace();
		} else {
			this.submitBtnRenderInPlace = false;
		}
	}

	@action
	unregisterStickyListener() {
		this.inViewport.stopWatching(this.stickyTarget);
	}

	@action
	onTogglePredictionState() {
		this.togglePrediction.perform();
	}


	@action
	setChildReference() {
		if (this.args?.setReferenceToParent) {
			this.args?.setReferenceToParent(this);
		}
	}

	@action
	onFocusIn() {
		this.initCtrlEnterService();
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.ctrlEnterService.unInitialize();

		if(!this.modelSchema.archived) {
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setValue, this, this.setMarketplaceValue);
			this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.click, this, this.initMarketplaceActions);
		}
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.interfaceValue, this, this.dynamicFormSchema);
		this.marketplaceAdapter.off(MarketplaceConstants.emitableEvents.setOptions, this, this.setOptionsHandler);

		this.propertyForm.off('triggerClosureStatusValidation', this, this.onStatusUpdate);
		this.propertyForm.off('validationFailure', this, this.onValidationFailure);
		this.propertyForm.off('resetCustomFields', this, this.resetCustomFieldsCB);
		this.propertyForm.off('resetDataAfterUpdateSuccess', this, this.resetDataAfterUpdateSuccess);


		if(this.allowBRToExecuteFromOutsidePropPane) {
			this.propertyForm.off('triggerBrExecution', this, this.executeBusinessRules);
			this.propertyForm.off('triggerDynamicNFSFieldsValidation', this, this.validateDynamicNFSFields);
		}

		if(this.isChangeModule) {
			this.changesService.off('saveChangeFromAssetCollision', this, this.updateModelSchema);
			this.propertyForm.off('mandateFieldsFromCloseFailure', this, this.mandateFieldsBasedOnStatus);
		}

		this.propFormEl?.removeEventListener('focus', this.focusSubmitBtn);
	}

	focusProperties() {
		const sidebarContainer = document.getElementById(WIDGET_SIDEBAR);
		/**
		 * onScrollEnd fn is observing the scroll, it need to call before scrollToWidget,
		 * so addEventListener will add properly on elem,
		 * scrollToWidget will trigger the scroll to widget
		*/
		this.widgetsSidebar.onScrollEnd(sidebarContainer).then(openFirstDropdown);

		this.widgetsSidebar.scrollToWidget(this.propertiesWidgetId, true);
		const propertySection = document.querySelector('.tcpr-prop-section');
		const firstDropdown = propertySection.querySelector('.ember-power-select-trigger');


		function openFirstDropdown() {
			// dropdown need a mousedown event instead of click and button property set to 0, to work
			const ev = new Event('mousedown');
			ev.button = 0;
			firstDropdown.focus();
			firstDropdown.dispatchEvent(ev);
		}
	}
}
