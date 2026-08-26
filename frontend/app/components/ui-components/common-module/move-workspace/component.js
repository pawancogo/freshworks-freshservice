import Component from '@glimmer/component';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { action, computed } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';
import AllyUtils from 'freshservice/utils/ally-utils';
import { WORKSPACE_STATES, GLOBAL_WORKSPACE_TEMPLATE_TYPE, MOVE_WS_PAYLOAD_ATTR_MAP_BY_MODULE,GLOBAL_WORKSPACE_DISPLAY_ID,
	PRIMARY_WORKSPACE_DISPLAY_ID, } from 'freshservice/constants/workspace/common';
import { filterAgentsByWorkspaceFuntion, sortWorkspaces, filterObjectsByKey, filterRulesByFields } from 'freshservice/utils/workspace';
import { handleMoveWorkspaceSuccess, handleMoveErrors } from 'freshservice/utils/workspaces-utils';
import { setChoices } from 'freshservice/utils/business-rule-executor';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import {
	BUSINESS_RULES_URL,
	customFieldNamePrefix,
	getBRSupportedModules
} from 'freshservice/constants/business-rule-executor';
import { LOCATION_LOOKUP_API } from 'freshservice/constants/common/form-field-configs/default';
import { NEW_ENTITY_FORM_CALLBACK } from 'freshservice/constants/common/form-callbacks/new-entity';
import { MOVE_WS_FORM_FIELDS } from 'freshservice/constants/tickets/details';
import fieldsBuilder from 'freshservice/utils/fields-builder';

const EMPTY_OPTION = {
	id: undefined,
	value: '',
	name: '--'
}

export default class UiComponentsCommonModuleMoveWorkspaceComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('locations') locationsService;
	@service ('workspaces') workspacesService;

	@tracked selectedWorkspace;
	@tracked selectedGroup;
	@tracked selectedAgent;
	@tracked agentsList;
	@tracked workspaceAgentGroups = {
		@tracked agents: [],
		@tracked groups: []
	};
	@tracked disableAgentGroups = true;
	@tracked showDeleteConfirmModal = false;

	isTicketModule = this.moduleConfig.module === 'ticket';

	brExecutor;
	modelSchema = {};
	hasBRSupport = this.currentAccount.hasFeature('business_rules') && getBRSupportedModules(this.currentAccount).includes(this.moduleConfig.module);

	translatedModuleName = this.intl.t(`fs.modules.${this.moduleConfig.module}`);
	translatedCapitalizedModuleName = this.intl.t(`fs.modules.${this.moduleConfig.moduleCapitalized}`);
	translatedCapitalizedModulePlural = this.intl.t(`fs.modules.${this.moduleConfig.modulePluralCapitalized}`);

	// TODO : Remove ticket specific translations from component invocation, replace here with common move keys, when we add translations
	title = this.intl.t(this.args.moveTitle, {module: this.intl.t(`fs.modules.${this.moduleConfig.module}`)});
	infoMsg = this.intl.t(this.args.moveInfoMsg, {module: this.intl.t(`fs.modules.${this.moduleConfig.module}`)});

	get moduleConfig() {
		return this.args.config;
	}

	get isSingleAction() {
		return this.selectedIds.length === 1;
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	// eslint-disable-next-line ember/require-computed-property-dependencies
	@computed('args.workspaceFieldBrState')
	get workspaces() {
		let stateTypeFilter;
		if (this.isTicketModule) {
			let allowedWorkspaceIds = this.currentUser.userData.privileged_workspaces['manage_tickets'] || [];
			stateTypeFilter = ({ state, templateType, id }) => (
				(state === WORKSPACE_STATES.ACTIVE &&
				templateType !== GLOBAL_WORKSPACE_TEMPLATE_TYPE) ||
				allowedWorkspaceIds.includes(+id)
			)
		} else {
			stateTypeFilter = ({ state, templateType }) => (
				state !== WORKSPACE_STATES.ARCHIVED &&
				templateType !== GLOBAL_WORKSPACE_TEMPLATE_TYPE
			)
		}
		let _workspaces =  this.args.filteredWorkspaces || this.store.peekAll('workspace').filter(stateTypeFilter);

    sortWorkspaces(_workspaces, this.currentAccount.workspaceOrderedIds);

		// process BR field state
		const workspaceFieldBrState = this.args.workspaceFieldBrState;
		if (workspaceFieldBrState?.choices) {
			workspaceFieldBrState.choices.forEach(action => {
				setChoices(_workspaces || [], action.values, action.property === 'remove');
			});
		}

		return _workspaces;
	}

	get selectedIds() {
		return this.args.selectedEntities.map((entity) => entity.displayId);
	}

	get formSchema() {
		let fields = this.moduleFieldsService[`${this.moduleConfig.module}FormFields`];

		const { parentConfig } = this.args
		if (fields) {
			fields = fields.rejectBy('name', 'workspace_id');

			let options = {
				module: this.moduleConfig.module,
				defaultFieldMap: parentConfig.fieldsMap,
				excludedFields: parentConfig.excludedFields,
				fieldConfig: parentConfig.fieldConfig,
				allowRenderLikeSIC: this.moduleConfig.allowRenderLikeSIC,
				hasEditPermission: parentConfig.editable,
				locationLookupApiLink: `${this.fetch.host}${LOCATION_LOOKUP_API}`,
				shouldUsePosition: true,
				workspaceId: this.selectedWorkspace.id || GLOBAL_WORKSPACE_DISPLAY_ID,
				subModule: this.modelSchema.type,
				formType: parentConfig.formType,
			}

			let schema = fieldsBuilder(
				fields,
				this.intl,
				this.currentAccount,
				this.currentUser,
				this.agentsGroupsService,
				this.locationsService,
				NEW_ENTITY_FORM_CALLBACK.bind(null, options)
			);

			schema.formOptions = {
				allowRenderLikeSIC: this.moduleConfig.allowRenderLikeSIC,
				reApplyValidations: true,
				allowMissingOrRenamedChoice: true,
				setLabelTitle: true
			};

			return schema;
		}

		return { fields: [] };
	}

	@action
	focusTrigger() {
		AllyUtils.focusToElement(this.args.modalTriggerId);
	}

	@action
	onWorkspaceChange(option) {
		this.selectedWorkspace = option;
		this.selectedGroup = null;
		this.selectedAgent = null;

		// `parentConfig` isn't currently available for the list page, as business rule execution isn't supported in bulk updates. We need to test the impact if we use `parentConfig` for other list page use cases.
		if (this.hasBRSupport && this.args?.parentConfig?.fieldsMap) {
			this.initBusinessRules(this.selectedWorkspace.id);
		}
	}

	@action
	onGroupChange(option) {
		this.selectedGroup = option;
		this.selectedAgent = null;
		this.executeBusinessRules();
	}

	@action
	onAgentChange(value) {
		this.selectedAgent = value;
		this.executeBusinessRules();
	}

	@action
	filterAgentGroupsByWorkspace() {
		this.setAgentsAndGroups();
		this.agentsList = this.workspaceAgentGroups.agents;
		this.disableAgentGroups = false;
	}

	@action
	setAgentsAndGroups() {
		let workspaceId = +this.selectedWorkspace.id;
		let workspaceAgents = this.agentsGroupsService.agents.filter(agent => !agent.deleted && agent.workspaceIds?.includes(workspaceId))
		this.workspaceAgentGroups.agents = [EMPTY_OPTION, ...filterAgentsByWorkspaceFuntion(workspaceAgents, workspaceId, this.currentAccount, this.store, this.moduleConfig.module)];
		this.workspaceAgentGroups.groups = [EMPTY_OPTION, ... this.agentsGroupsService.groups.filter(group => (group.workspaceId === workspaceId))];
	}

	@action
	checkAndMoveWorkspace() {
		let hasStatusPageIncident = this.args.selectedEntities.some(entity => !!entity.statusPageRefId);
		if (hasStatusPageIncident) {
			this.showDeleteConfirmModal = true;
		} else {
			this.submitMoveWorkspace.perform();
		}
	}

	@action
	closeModal() {
		this.args.updateModal?.(`move${this.moduleConfig.moduleCapitalized}Modal`, false);
	}

	
	moveSuccessCallback(response) {
		const failedEntityIds = (errorResponse) => {
			return errorResponse?.reduce((acc, item) => {
				acc = acc.concat(item.ids);
				return acc;
			}, []);
		}
		
		handleMoveWorkspaceSuccess(response, {
			intl: this.intl,
			flashMessages: this.flashMessages,
			isTicketModule: this.isTicketModule,
			isSingleAction: this.isSingleAction,
			args: this.args,
			translatedCapitalizedModuleName: this.translatedCapitalizedModuleName,
			translatedCapitalizedModulePlural: this.translatedCapitalizedModulePlural,
			failedEntityIdsFn: failedEntityIds.bind(this),
			closeModal: () => this.closeModal(),
			isFromAlterWorkspace: false
    });
	}

	getAttributeNameByModule(attrName) {
		const attributeMap = MOVE_WS_PAYLOAD_ATTR_MAP_BY_MODULE[this.moduleConfig.module] || MOVE_WS_PAYLOAD_ATTR_MAP_BY_MODULE['default'];
		return attributeMap[attrName];
	}

	generateMovePayload() {
		return {
			workspace_id: +this.selectedWorkspace.id,
			[this.getAttributeNameByModule('group')]: +this.selectedGroup?.id || null,
			[this.getAttributeNameByModule('agent')]: +this.selectedAgent?.id || null,
		}
	}

	generateMultipleSubmitBody() {
		const movePayload = this.generateMovePayload();
		return {
			ids: this.isTicketModule ? this.selectedIds?.toString() : this.selectedIds,
			...movePayload
		}
	}

	@(task(function* () {
		let url, movePayload;
		if(this.isSingleAction) {
			url = this.moduleConfig.API.singleMoveWs.replace(':id', this.selectedIds[0]);
			movePayload = this.generateMovePayload();

		} else {
			url = this.moduleConfig.API.moveWorkspace;
			movePayload = this.generateMultipleSubmitBody();
		}

		yield this.fetch.request(url, {
			method: 'PUT',
			body: movePayload
		}, null, this.moduleConfig?.microserviceModule).then((response) => { // For modules whose API is in microservice, we need to pass the microservice name eg; journey
			this.moveSuccessCallback(response);
		}).catch(e => {
			handleMoveErrors.call(this, e, {
				flashMessages: this.flashMessages,
				intl: this.intl,
				moduleConfig: this.moduleConfig
			});
		});
	}).drop())
	submitMoveWorkspace;

	@(task(function* (value) {
		yield this.moduleFieldsService.fetchModuleFields.perform(this.moduleConfig.module, null, value);
	}).restartable())
	fetchWorkspaceFormFields;

	initBusinessRules(workspace_id) {

		this.fetchWorkspaceFormFields.perform(workspace_id || GLOBAL_WORKSPACE_DISPLAY_ID);

		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.moduleConfig.module)}`);

		const prefix = customFieldNamePrefix[this.moduleConfig.module],
			url = BUSINESS_RULES_URL({
				moduleType: this.moduleConfig.module,
				cfNamePrefix: (prefix ? prefix.formSchema : ''),
				workspaceId: this.isMultiWorkspaceMode ? (workspace_id || GLOBAL_WORKSPACE_DISPLAY_ID) : PRIMARY_WORKSPACE_DISPLAY_ID
			});

		this.fetch.request(url).then((res) => {
			if (!res?.business_rules?.length) return;

			res.business_rules = filterRulesByFields(res.business_rules,MOVE_WS_FORM_FIELDS);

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
					workspaces: this.workspacesService,
					workspaceData: res?.workspace || {}
				},
				moduleConfig = {
					isChildTicket: false,
					isParentTypeIncident: false,
					isParentTypeMajorIncident: false,
					module: this.moduleConfig.module,
					onFieldStateChange: () => {},
					onModelPropertyUpdate: () => {},
					prefix
				},
				brConfig = { business_rules: res.business_rules, services};

			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
			this.brFieldStates = this.brExecutor.nonFormSchemaFields;

			this.modelSchema.business_rules = { data: res.business_rules, services };
			this.modelSchema.brFieldStates = this.brFieldStates;
			this.modelSchema.brExecutor = this.brExecutor;
			this.modelSchema.brExecutor.formSchema = this.formSchema;

			this.executeBusinessRules();
		});

	}

	executeBusinessRules(trigger, resetFieldStates = false) {
		this.setModelSchemaValues();
		this.brExecutor?.execute(this.formSchema, this.modelSchema, trigger, resetFieldStates);
		this.getGroupAndAgentFromBr();
	}

	setModelSchemaValues () {
		this.modelSchema.workspaceId = this.selectedWorkspace?.id;
		this.modelSchema.groupId = this.selectedGroup?.id;
		this.modelSchema.responderId = this.selectedAgent?.id;
	}
	getGroupAndAgentFromBr () {
		let agentsList;
		this.setAgentsAndGroups();

		if(this.selectedGroup?.id) {
			agentsList = [EMPTY_OPTION, ...this.workspaceAgentGroups.agents.filter(agent => agent?.memberOf?.includes(+this.selectedGroup.id))];
		} else {
			agentsList = this.workspaceAgentGroups.agents;
		}

		const fields = MOVE_WS_FORM_FIELDS;
		this.brChoices = {};
		this.brExecutor?.formFields?.forEach(field => {

			if(fields.includes(field.name)){
				field?.getChoices && (this.brChoices[field.name] = field?.getChoices?.filter(choice => choice.id ?? null).map(choice => choice.id));
			}
		})

		if(this.brChoices['responder_id']) {
			agentsList = [EMPTY_OPTION, ...filterObjectsByKey(agentsList,this.brChoices['responder_id'])];
		}
		if(this.brChoices['group_id']) {
			this.workspaceAgentGroups.groups = [EMPTY_OPTION, ...filterObjectsByKey(this.workspaceAgentGroups.groups,this.brChoices['group_id'])];
		}
		this.agentsList = agentsList;
	}
}
