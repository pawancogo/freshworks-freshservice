import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import  EmberObject, { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { getManageSettingsOptions, getAgentAssignmentSettings, ASSIGNMENT_SCORE_DISTRIBUTION } from 'freshservice/constants/admin/assignment-policies';
import { A } from '@ember/array';
import { NO_VALUE_OPS_LIST, getConfigByOperator, getConfigByFieldName, MULTI_DROPDOWN_FIELD_TYPES, processValueByField, getValueByField } from 'freshservice/constants/ui-components/condition-filter';

class FormObj {
  @tracked name;
  @tracked description;
  @tracked agentAssign;

  constructor(obj = {}) {
    this.name = obj.name || '';
    this.description = obj.description || '';
    this.agentAssign = obj.agentAssign ?? true;
  }
}
export default class AssignmentPolicyFormComponent extends Component {
	@tracked formObj = new FormObj();
	@tracked showDescription = Boolean(this.formObj.description);
	@tracked filterChoices;
	@tracked filterObj = { fields: A([]), conditionType: 'all' };
	@tracked formSubmitted = false;
	@tracked showManageSettings = false;
	@tracked selectedSetting;
	@tracked showPolicyPreview;
	@tracked previewPolicyConfig;
	@tracked isPreviewTriggered = false;
	@tracked showManageSkillsSlider = false;
	@tracked toggleState = { loadActive: false, skillActive: false };
	@tracked disableDragHandle = true;
	@tracked agentAssignmentSettings;
	@tracked isDeactivated;

	@service intl;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service moment;
	@service store;

	wsPrefix = workspaceUrlPrefix();
	manageSettings = getManageSettingsOptions(this.currentAccount, this.currentUser);
	assignmentSettingsConfig = {
		load: { scoreId: 'load_score' }, skill: { scoreId: 'skill_score' }
	};
	orderBasedScores = ASSIGNMENT_SCORE_DISTRIBUTION.ORDER_BASED_SCORES;

	constructor() {
		super(...arguments);
		this.initializeSettings();
		this.fetchFilterFields.perform();
	}

	get isEnterprisePlan() {
		return ['Enterprise'].includes(this.currentAccount.subscription?.subscription_plan);
	}

	get canShowSkillSetting() {
		return (this.currentAccount?.hasTempFeature?.('itsm_irp_agent_skills')
			&& this.currentAccount.hasFeature('skill_based_routing')
			&& this.isEnterprisePlan) ||  this.isDeactivated;
	}


	get policyTitle() {
		const { isEditForm } = this.args;

		if (!isEditForm) {
			return this.intl.t('fs.assignment_policies.create_policy');
		}

		return this.intl.t(
			this.disabledEdit
			? 'fs.assignment_policies.view_policy'
			: 'fs.assignment_policies.edit_policy'
		);
	}

	get showLoader() {
		return this.fetchFilterFields.isRunning || this.loadPolicyData.isRunning;
	}

	get showNameFieldError() {
		return this.formSubmitted && !this.formObj.name;
	}

	get showFilterFieldError() {
		return (this.formSubmitted || this.isPreviewTriggered) && !this.filterObj.fields.length
	}

	get assignToAllActive() {
		return this.formObj.agentAssign;
	}

	get saveBtnText() {
		return this.args.isEditForm ? this.intl.t('fs.common.update') : this.intl.t('fs.common.create');
	}

	get settingsHeadingKey() {
		return this.canShowSkillSetting
			? this.intl.t('fs.assignment_policies.settings_heading')
			: this.intl.t('fs.assignment_policies.settings_heading_without_skills');
	}
	get disabledEdit() {
		return this.args.isEditForm && (this.isDeactivated || !this.currentUser.hasAbility('edit_assignment_policies', this.currentAccount.currentWorkspaceId));
  }

	get currentWsName() {
		const workspace = this.currentAccount.isSingleWsMode ? this.store.peekAll('workspace').findBy('primary', true) : this.store.peekRecord('workspace', this.currentAccount.currentWorkspaceId);
		return workspace?.name || '';
	}

	get showDragHandle() {
		return this.agentAssignmentSettings?.length > 1;
	}

	get disabledPolicyTooltipMessage() {
		if (this.isDeactivated) {
			if(!this.isEnterprisePlan) {
				return this.intl.t('fs.assignment_policies.policy_view_downgrade_tooltip');
			} else if(!this.currentAccount.isFreddyAgentSkillEnabled) {
				return this.intl.t('fs.assignment_policies.policy_view_disabled_tooltip');
			} else {
				return this.intl.t('fs.assignment_policies.policy_view_migration_in_progress');
			}
		} else {
			return this.intl.t('fs.assignment_policies.no_edit_permissions');
		}
	}

	@action
	initializeSettings() {
		this.agentAssignmentSettings = getAgentAssignmentSettings(this.toggleState, this.canShowSkillSetting);
	}

	get addDescFieldHidden() {
		return !this.showDescription && this.disabledEdit;
	}

	@action
	setDescription() {
		this.showDescription = true;
	}

	@action
	toggleSetting(settingConfig, value) {
		const valuePath = settingConfig.valuePath;

		this.toggleState[valuePath] = value;
		this.determineDragHandleState();
		this.updateSettingsOrder();
	}

	@action
	updateSettingsOrder() {
		// Update the settings with current toggle states, but preserve the current order
		const currentOrder = this.agentAssignmentSettings || [];
		const newSettings = getAgentAssignmentSettings(this.toggleState, this.canShowSkillSetting);

		// Preserve the current order by mapping the new settings to the current order
		this.agentAssignmentSettings = currentOrder.map(item => {
			const newSetting = newSettings.find(s => s.id === item.id);
			return newSetting || item;
		});
	}

	@action
	onSettingsReorder(newOrder) {
		// Update the settings order
		this.agentAssignmentSettings = newOrder;
	}

	@action
	onCancel() {
		this.router.transitionTo('admin.policies-rules.ticket-assignment-policy.index');
	}

	@action
	onManageSettingClick(setting) {
		switch (setting.key) {
			case 'skills':
				this.showManageSkillsSlider = true;
				break;
			case 'work_schedule':
			case 'load':
				this.selectedSetting = setting;
				this.showManageSettings = true;
				break;
		}
	}

	updateAgentAssign(obj, property, value) {
		set(obj, property, value);
	}

	determineDragHandleState() {
		// Check toggleState directly since it's updated before this method is called
		// This works for current settings and will work for future settings too
		const allActive = Object.values(this.toggleState).every(value => value === true);
		this.disableDragHandle = !allActive;
	}

	@action
	showPolicyPreviewModal() {
		const isValid = this.validateFilterConditions();

		this.isPreviewTriggered = true;
		if(!isValid) return;

		this.previewPolicyConfig = {
			policyConfig: this.preparePayload(),
			filterObject: this.filterObj
		}
		this.showPolicyPreview = true;
	}

	@action
	closePreview() {
		this.showPolicyPreview = false;
		this.isPreviewTriggered = false;
	}

	processFilterFields(fields, meta) {
		return fields.map((field) => {
			const selectedParentField = this.filterChoices.find(choice => choice.name === field.evaluate_on);
			const fieldChoices = selectedParentField?.choices?.map(choice => ({ ...choice, value: choice.column_name || choice.name, text: choice.label })) || [];
			let updatedField = getConfigByFieldName({ selectedParentField }, fieldChoices, field.name);
			if(updatedField) {
				const isChoicesPresent = Object.keys(updatedField.selectedFieldChoice[0]?.choices || {}).length > 0;
				const operator = updatedField.domType === 'checkbox' ? 'is' : field.operator
				updatedField = getConfigByOperator(updatedField, operator , this.args.module ,this.intl, this.currentAccount.currentWorkspaceId);
				updatedField.selectedParentField = selectedParentField;
				if(isChoicesPresent) {
					const choices = updatedField.selectedFieldChoice[0].choices;
					if(Array.isArray(field.value)) {
						const selected = [];
						field.value.forEach(val => {
							if(choices[val]) {
								selected.push(val);
							}
						});
						updatedField.fieldVal = selected;
					}
					else if(choices[field.value]) {
						updatedField.fieldVal = field.value;
					}
				}
				else {
					updatedField.fieldVal = processValueByField(field, updatedField.domType, meta, this.moment);
				}
			}
			return EmberObject.create({ ...(updatedField || { errorMessage: this.intl.t('fs.assignment_policies.condition_field_invalid_error_msg') }) });
		})
	}

	getterForDropdown(fieldType) {
		if(MULTI_DROPDOWN_FIELD_TYPES.includes(fieldType)) {
			return 'multi_select_fields';
		}
		if(fieldType === 'custom_lookup') {
			return 'lookup_fields';
		}
		return;
	}

	prepareFilterFieldsPayload(fields) {
		return fields.map((field) => {
			const isDropdownField = ['dropdown_blank', 'choicelist', 'multiselect_choicelist', 'dropdown'].includes(field.domType);
			const dropdownObj = isDropdownField ? {
				getter : this.getterForDropdown(field.fieldType),
				field_type: field.fieldType
			} : {};
			return {
				name: field.fieldName,
				operator: field.domType === 'checkbox' ? field.fieldVal  : field.conditionName,
				value: getValueByField(field),
				evaluate_on: field.selectedParentField.name,
				data_source: field.dataSource,
				...dropdownObj
			}
		})
	}

	preparePayload() {
		const enabledSettings = this.agentAssignmentSettings.filter(setting => setting?.value);

		const assignmentConfig = {
			availability: this.formObj.agentAssign,
			load_score: 0,
			skill_score: 0
		};

		/**
		 * Distribute scores based on enabled settings:
		 * If only one setting is enabled → give full score (100) to that setting.
		 * If both skill and load settings are enabled → give weighted scores (70/30) depending on which one appears first.
		 */

		if (enabledSettings.length === 1) {
			// Only one enabled - give it 100
			const setting = enabledSettings[0];
			const config = this.assignmentSettingsConfig[setting.id];
			assignmentConfig[config.scoreId] = ASSIGNMENT_SCORE_DISTRIBUTION.SINGLE_SETTING_SCORE;
		} else if (enabledSettings.length > 1) {
			// Distribute based on ORDER (first gets 70, second gets 30)
			enabledSettings.forEach((setting, index) => {
				const config = this.assignmentSettingsConfig[setting.id];
				assignmentConfig[config.scoreId] = this.orderBasedScores[index] || ASSIGNMENT_SCORE_DISTRIBUTION.DEFAULT_SCORE;
			});
		}

		return {
			name: this.formObj.name,
			description: this.formObj.description,
			module_type: 'ticket',
			data: {
				assignment_config: assignmentConfig,
				conditions: {
					[this.filterObj.conditionType]: this.prepareFilterFieldsPayload(this.filterObj.fields),
				},
			},
		};
	}

	processData(data, meta) {
		const formValues = {
			name: data.name,
			description: data.description,
			agentAssign: data.data?.assignment_config?.availability,
		}
		this.formObj = new FormObj(formValues);
		this.isDeactivated = data.deactivated;

		// Set toggle states based on scores
		Object.keys(this.assignmentSettingsConfig).forEach(key => {
			const config = this.assignmentSettingsConfig[key];
			const score = data.data?.assignment_config?.[config.scoreId] || ASSIGNMENT_SCORE_DISTRIBUTION.DEFAULT_SCORE;
			this.toggleState[`${key}Active`] = score > ASSIGNMENT_SCORE_DISTRIBUTION.DEFAULT_SCORE;
		});
		this.determineDragHandleState();

		// Determine the order from the scores (higher score comes first)
		const settings = getAgentAssignmentSettings(this.toggleState, this.canShowSkillSetting);
		const sortedSettings = settings.sort((a, b) => {
			const firstItemScore = data.data?.assignment_config?.[this.assignmentSettingsConfig[a.id]?.scoreId] || 0;
			const secondItemScore = data.data?.assignment_config?.[this.assignmentSettingsConfig[b.id]?.scoreId] || 0;
			return secondItemScore - firstItemScore;
		});

		this.agentAssignmentSettings = sortedSettings;

		const selectedConditionType = Object.keys(data.data?.conditions)[0] || 'all';
		this.filterObj = {
			fields: A(this.processFilterFields(data.data?.conditions[selectedConditionType] || [], meta)),
			conditionType: selectedConditionType,
		};
	}

	handleError(err) {
		const msg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
		if(err.code === 'invalid_id') {
			this.flashMessages.danger(err.message);
			this.router.transitionTo('admin.policies-rules.ticket-assignment-policy.index');
			return;
		}
		this.flashMessages.danger(msg);
	}

	validateFilterConditions() {
		let isError = !this.filterObj.fields.length;
		const updatedArr = this.filterObj.fields.map((field) => {
			let formattedVal;
			let isIncompleteField = !field.fieldName || !field.conditionName;
			if(field.fieldName && field.conditionName && !NO_VALUE_OPS_LIST.includes(field.conditionName)) {
				formattedVal = typeof field.fieldVal === "string" ? field.fieldVal.trim() : field.fieldVal;
				isIncompleteField = !formattedVal || (Array.isArray(formattedVal) && formattedVal.length < 1);
			}
			field = EmberObject.create({
				...field,
				fieldVal: formattedVal,
				errorMessage: isIncompleteField ? this.intl.t('fs.validation.incomplete_field') : ''
			})
			isError = isError || isIncompleteField;
			return field;
		})

		if(isError) {
			this.filterObj = { ...this.filterObj, fields: A(updatedArr) };
		}
		return !isError;
	}

	@(task(function* () {
		yield this.fetch.request(`${this.wsPrefix}assignment-policies/${this.router.currentRoute?.params?.id}`)
			.then((res) => {
				this.processData(res.policies, res.meta);
			})
			.catch(err => {
				this.handleError(err);
			})
	}).drop())
	loadPolicyData;

	@(task(function* () {
		const isValid = this.validateFilterConditions();
		this.formSubmitted = true;
		if (isValid && this.formObj.name) {
			const url = this.args.isEditForm ? `${this.wsPrefix}assignment-policies/${this.router.currentRoute?.params?.id}` : `${this.wsPrefix}assignment-policies`;
			yield this.fetch.request(url,
					{
						method: this.args.isEditForm ? 'PUT' : 'POST',
						body: this.preparePayload()
					}
				)
				.then(() => {
					this.flashMessages.success(
						this.intl.t(this.args.isEditForm ? 'fs.assignment_policies.policy_updated' : 'fs.assignment_policies.policy_created'));
					this.router.transitionTo('admin.policies-rules.ticket-assignment-policy.index');
				})
				.catch(err => {
					this.handleError(err);
				})
		}
	}).drop())
	savePolicy;

	@(task(function* () {
		yield this.fetch.request(`${this.wsPrefix}assignment-policies/filter_component_source_data?modules[]=${this.args.module}&modules[]=requester`)
			.then(res => {
				this.filterChoices = res;
				if (this.args.isEditForm) {
					this.loadPolicyData.perform();
				}
			})
			.catch(err => {
				this.handleError(err);
			})
	}).drop())
	fetchFilterFields;
}
