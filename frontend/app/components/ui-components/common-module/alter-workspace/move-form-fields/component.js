// Ember imports
import Component from '@glimmer/component';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed, set, action, setProperties } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { camelize } from '@ember/string';
import { run } from '@ember/runloop';
import { task, timeout } from 'ember-concurrency';

// BR related
import { buildValidations } from 'ember-cp-validations';
import BusinessRuleExecutor from 'freshservice/Class/business-rule-executor';
import {
	customFieldNamePrefix,
	MOVE_FORM_PREFIX,
	BUSINESS_RULES_URL
} from 'freshservice/constants/business-rule-executor';

// Utils
import populateValidations from 'freshservice/utils/populate-validations';
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { filterAgentsByWorkspaceFuntion } from 'freshservice/utils/workspace';
import { normalizeResponse } from './utils';
import { SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT } from 'freshservice/utils/model-serializer-util';

// Form related
import { COMMON_FIELDS_VALIDATORS } from 'freshservice/constants/common/validator';
import { LOCATION_LOOKUP_API } from 'freshservice/constants/common/form-field-configs/default';
import { NEW_ENTITY_FORM_CALLBACK } from 'freshservice/constants/common/form-callbacks/new-entity';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { MODULE_CONSTANTS_MAP } from 'freshservice/constants/business-rule-constants';



export default class MoveFormFieldsComponent extends Component {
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
	@service workspaces;
	@service('module-service') moduleService;
	@service moment;
	@tracked selectedWorkspace;
	brExecutor;

	@tracked allRules = {};

	_reApplyValidationToggle = false;

	constructor() {
		super(...arguments);
		this.module_constants = {...MODULE_CONSTANTS_MAP};
		this.initBusinessRules.perform(GLOBAL_WORKSPACE_DISPLAY_ID).then(() => {
			this.afterFieldChange();
		});
	}

	get formSchema() {
		const module = this.args.config.module;
		let fields = this.moduleFieldsService[`${module}FormFields`];
		let {
			defaultFieldMap,
			fieldConfig,
			subType,
			getWorkspaces,
			excludedFields,
			filterWorkspaceChoices,
			supportedFieldsForMoveForm
		} = this.module_constants[module];

		if (typeof fieldConfig === 'function') {
			fieldConfig = fieldConfig(this);
		}
		if (fields) {
			const options = {
				defaultFieldMap,
				fieldConfig,
				module,
				subType,
				filterWorkspaceChoices,
				locationLookupApiLink: `${this.fetch.host}${LOCATION_LOOKUP_API}`,
				workspaceId: this.selectedWorkspace,
				excludedFields
			};
			if (filterWorkspaceChoices && typeof getWorkspaces === 'function') {
				 options.workspacesToShow = getWorkspaces.apply(this);
			}

			let workspaceField = fields.find(fields => fields.name === 'workspace_id');
			if (workspaceField) {
				workspaceField.choices = workspaceField.choices.filter(({ id }) => id !== GLOBAL_WORKSPACE_DISPLAY_ID);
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
				reApplyValidations: false
			};
	
			schema.fields = schema.fields
				.filter(field => supportedFieldsForMoveForm.includes(field.name))
			return schema;
		}
		// default case
		return { fields: [] };
	}

	@computed('formSchema')
	get mfFormSchema() {
		let schema = window.structuredClone(this.formSchema);
		const supportedFieldsForMoveForm = this.module_constants[this.args.config.module].supportedFieldsForMoveForm;
		
		schema.fields = schema.fields
		.sort((a, b) => supportedFieldsForMoveForm.indexOf(a.name) - supportedFieldsForMoveForm.indexOf(b.name))
		.map(field => {
			/**
			 * In bulk, the list filter overrides {Module}FormFields' workspace choices, so this has to be reset here.
			 * Ideally the filters should not tamper {Module}FormFields. The below block can be removed once that is fixed.
			 * */ 
			if (field.name === 'workspace_id' && this.args.isBulk) {
				let choices = this.store.peekAll('workspace').toArray().reduce((acc, ws) => {
					if (this.module_constants[this.args.config.module].getWorkspaces.apply(this).includes(+(ws.id))) {
						const serialized = SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT(ws, this.moment);
						acc.push({
							...serialized,
							id: +ws.id
						});
					}
					return acc;
				}, []);
				field.getChoices = choices;
			}

			field.originalName = field.name;
			field.name = MOVE_FORM_PREFIX + field.name;
			field.formSource = 'move_workspace';
			return field;
		});
		return schema;
	}


	setMyValidations() { // Responsible for showing field errors in UI
		let validationsJSON = populateValidations(this.mfFormSchema.fields, {
			camelize: true,
			customValidator: COMMON_FIELDS_VALIDATORS,
			disableCamelizeForCustomFields: true
		});
		let Validations = buildValidations(validationsJSON);
		Validations.apply(this.args.model);
		run.next(() => {
			this._reApplyValidationToggle = !this._reApplyValidationToggle;
			set(this.mfFormSchema.formOptions, 'reApplyValidations', this._reApplyValidationToggle);
		})
	}

	@(task (function* (workspaceId){
		try {
			const {
				cfNamePrefix,
				formType,
				itemId,
				reqId,
				reqForId,
				userType,
				moduleType
			} = {
				moduleType: this.args.config.module,
				cfNamePrefix: customFieldNamePrefix[this.args.config.module].formSchema,
				formType: 'edit_form',
				itemId: null,
				reqId: '',
				reqForId: '',
				userType: null,
				entityId: this.args.model?.displayId
			}
			const URL = BUSINESS_RULES_URL({
				moduleType,
				cfNamePrefix,
				formType,
				itemId,
				reqId,
				reqForId,
				userType,
				moduleId: this.args.model.displayId,
				workspaceId,
				ruleFilters: { filter_by_move_form_action: true }
			})
			let response = yield this.fetch.request(URL);
			return response;
		} catch(e) {
			if (window.FELogger) {
				window.FELogger.captureException(e);
			}
		}
	})).restartable() fetchRules;

	@(task(function*(workspaceId) {
		if (!this.currentAccount.hasFeature('business_rules') || this.args.isBulk) {
			return;
		}
		yield timeout(0);
		this.brExecutor = null;
		const prefix = customFieldNamePrefix[this.args.config.module];
		const services = {
			intl: this.intl,
			flashMessages: this.flashMessages,
			moduleService: this.moduleService,
			moduleFields: this.moduleFieldsService,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			agentsGroups: this.agentsGroupsService,
			locationsService: this.locationsService,
			workspaces: this.workspacesService,
			currentEntity: this.args.currentEntity
		},
		moduleConfig = {
			isChildTicket: false,
			isParentTypeIncident: false,
			isParentTypeMajorIncident: false,
			module: this.args.config.module,
			onFieldStateChange: () => {},
			onModelPropertyUpdate: () => {},
			prefix
		}
		let response = yield this.fetchRules.perform(workspaceId)
		services.currentUserData = response?.user || {};
		this.allRules = normalizeResponse(response);
		run.next(() => {
			let brConfig = { business_rules: this.allRules, services };
			this.brExecutor = new BusinessRuleExecutor(moduleConfig, brConfig);
		});
	})) initBusinessRules
	
	/**
	 * Clear existing values of dependent fields
	 * @param {String} fieldName 
	 */
	prepareForFieldChange(fieldName) {
		const fieldsToClear = this.module_constants[this.args.config.module].dependencyMapping[fieldName] || [];
		fieldsToClear.forEach((depFieldName) => set(this.args.model, camelize(MOVE_FORM_PREFIX + depFieldName), undefined));
	}

	afterFieldChange() {
		run.next(() => {
			this.brExecutor?.execute(this.mfFormSchema, this.args.model, undefined, true, () => {
				// ensure workspace choices are filtered based on user permissions by auto reversals/set options
				const wsField = this.mfFormSchema.fields.findBy('name', `${MOVE_FORM_PREFIX}workspace_id`);
				const allowedWorkspaces = this.module_constants[this.args.config.module].getWorkspaces.apply(this);
				wsField.getChoices = wsField.getChoices.filter(({ id }) => allowedWorkspaces.includes(id))	;
			});
		});
	}

	@action
	async onFieldChange(a, property, newValue) {
		let selectedWsId = parseInt(this.args.model[camelize(MOVE_FORM_PREFIX) + 'WorkspaceId']);

		const getAgents = ({ workspaceId , groupId }) => {
			let agents = [];
			if (workspaceId && groupId) {
				agents = this.agentsGroupsService.groups
						.findBy('id', groupId)
						.agents
						.filter(agent => agent.memberOf.includes(+groupId))
						.sortBy('name');
			}

			if (workspaceId && !groupId) {
				agents = this.agentsGroupsService.agents
					.filter(agent => agent.deleted === false && agent.workspaceIds?.includes(+workspaceId));
			}

			let result = filterAgentsByWorkspaceFuntion(agents,
				selectedWsId,
				this.currentAccount,
				this.store,
				this.args.config.module)
					.map(({ id, displayName }) => ({ id, value: displayName }));
			return result;
		}

		if (selectedWsId) {
			let agentField = this.mfFormSchema.fields.find(field => field.name === `${MOVE_FORM_PREFIX}responder_id`);

			switch (property) {
				case camelize(MOVE_FORM_PREFIX) + 'WorkspaceId':
					{
						this.prepareForFieldChange('workspace_id');	
						let groups = this.agentsGroupsService.groups.reduce((acc, group) => {
							if (group.workspaceId === selectedWsId) {
								acc.push({ id: group.id, value: group.name });
							}
							return acc;
						}, []);
						let groupField = this.mfFormSchema.fields.find(field => field.name === `${MOVE_FORM_PREFIX}group_id`);
						set(groupField, 'getChoices', groups);
						set(agentField, 'getChoices', getAgents({ workspaceId: selectedWsId }));
						
						/*
							When ws is switched, we load local rules of selected ws.
							If we dont reset the field's state, it'll get carried over.
						*/
						const resetFieldStates = () => {
							this.mfFormSchema.fields.forEach((field) => {
								if (field.name !== property) {
									setProperties(field, {
										disabled: false,
										editable: true,
										// Forcing workspace field to be required always.
										required: field.name === `${MOVE_FORM_PREFIX}workspace_id` ? true : false,
										hidden: false
									})
								}
							});
							this.setMyValidations(); // to clear off required errors from the UI
						}

						resetFieldStates();
						await this.initBusinessRules.perform(selectedWsId);
						this.afterFieldChange();
					}
					break;
				case camelize(MOVE_FORM_PREFIX) + 'GroupId':
					this.prepareForFieldChange('group_id');	
					set(agentField, 'getChoices', getAgents({ workspaceId: selectedWsId, groupId: newValue }))
					this.afterFieldChange();
					break;
					
				default:
					this.afterFieldChange();
					break;
			}
		}
	}

	@action
	async onSave() {
		this.setMyValidations();
		let { validations } = await this.args.model.validate();
		if (this.brExecutor?.executeValidationRules(this.args.model) || validations.isInvalid) { 
			// Has exceptions
			this.args.model.hasErrors = true;
			return;
		}
		this.args.model.hasErrors = false;
		this.args.onSubmit?.();
	}
}
