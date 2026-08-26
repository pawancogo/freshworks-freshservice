import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { PLAYGOD_ADMIN_PRIVILEGE } from "freshservice/constants/admin/roles/common"
import { ROLE_TYPES, GROUPS_SCOPE_ID } from 'freshservice/constants/workspace/common';
import { getRolesScopeOperators } from 'freshservice/utils/workspaces-utils';
import { deepCloneNestedObject } from 'freshservice/utils/common';

export default class AgentRolesComponent extends Component {

	@service store;
	@service intl;
	@service currentUser;

	@tracked ruleNameInitiallyOpened = false;
	@tracked ruleConditionInitiallyOpened = false;
	@tracked nameRemainingChoices = [];
	@tracked conditionRemainingChoices = [];
	@tracked fields = this.args.roleFields || [];

	currentOperators = getRolesScopeOperators(this.intl);
	allOperators = deepCloneNestedObject(this.currentOperators);
	allRolesChoice = [];
	groupsScopeId = GROUPS_SCOPE_ID;

	get disableAddBtn() {
		return this.nameRemainingChoices.length === 0 || this.args.showAsDisabled;
	}

	get isAgentCanSelfEdit() {
		return this.args.agent ? this.args.agent.id != this.currentUser.userId : true;
	}

	get disableDeleteTooltip() {
		if (this.args.restrictManagerRemoval) {
			return this.intl.t('fs.workspaces.edit_silder_remove_manager_tooltip', { user_name: this.args.agent.name });
		}
		return this.args.disableDeleteTooltip;
	}

	constructor() {
		super(...arguments);
		this.setRolesGroupValues(this.args.roleFields);
		this.fetchRolesTask.perform();
	}

	@task(function* () {
		let page = 1;
		const per_page = 30; //Default limit of roles API
		let records;
		let allRoles = [];
		this.roles = [];
		do {
			records = yield this.store.query('role', { page, per_page });
			if (typeof records.meta?.co_pilot_lic_count !== 'undefined') {
				window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_copilot_lic_count = records.meta.co_pilot_lic_count;
				window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_copilot_used_lic_count = records.meta.used_co_pilot_count;
			}
			page++;
			records.forEach(role => {
				this.roles.push(role); 
				if(role.roleType != ROLE_TYPES.default && this.canShowRole(role)) {
					allRoles.push({
						text: role.name,
						value: role.id
					});
				}
			});
		} while (records.length === per_page);

		this.allRolesChoice = allRoles;
		this.conditionRemainingChoices = this.currentOperators;
		this.setRoleNameFieldRemainingChoice();
		this.args.setFreddyAIRoles?.(this.roles);
  }).drop()
	fetchRolesTask;

	canShowRole(role) {
		return !(this.args.excludePlayGodRoles && role.privileges.includes(PLAYGOD_ADMIN_PRIVILEGE))
	}
	// Used to show error message incase of invalid role fields
	@action
	onRoleFieldsAttrChange() {
		const roleFields = deepCloneNestedObject(this.args.roleFields);
		this.fields = roleFields;
		this.ruleConditionInitiallyOpened = false;
		this.ruleNameInitiallyOpened = false;
	}

	// set groups values of role before rendering in UI since it cause some rendering perfomance issue
	setRolesGroupValues(roleFields) {
		roleFields.forEach((field, index) => {
			const selectedGroups = field['selectedGroups'];
			if(selectedGroups) {
				set(this, `groups_${index}`, selectedGroups);
			}
		});
	}

	@action
	onAddAction() {
		const isEmptyRowExist = this.fields.find(field => field.fieldName === '');
		if(!isEmptyRowExist) {
			const newRowData = { fieldName: '', selectedFieldChoice: [] };
			this.fields = [...this.fields, newRowData];
			this.ruleNameInitiallyOpened = true;
			this.ruleConditionInitiallyOpened = true;
		}
	}

	@action
	onDeleteAction(index) {
		this.fields.splice(index, 1);
		this.fields = [...this.fields];
		this.setRoleNameFieldRemainingChoice();
		this.args.onRoleUpdate(this.fields);
	}

	@action onGroupSelect(index) {
		if(this.fields[index]['isIncompleteField']) {
			set(this.fields[index], 'isIncompleteField', false);
		}
		this.fields[index]['selectedGroups'] = this['groups_'+index];
		this.args.onRoleUpdate(this.fields);
	}

	setRoleNameFieldRemainingChoice() {
		this.nameRemainingChoices = this.allRolesChoice.filter((choice) => {
			return !this.fields.some(selectedChoice => selectedChoice.fieldName == choice.value);
		});
	}

	@action
	onNameChoiceUpdate(index, selectedRoleId) {
		const role = this.allRolesChoice.find(role => role.value == selectedRoleId);
		const newRoleData = {
			fieldName: role.value,
			selectedFieldChoice: [role],
			conditionName: '',
			selectedConditionChoice: []
		};
		this.fields[index] = newRoleData;
		this.fields = [...this.fields];
		this.setRoleNameFieldRemainingChoice();
		this.ruleNameInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = true;
		this.args.onRoleUpdate(this.fields);
	}

	@action
	onConditionChoiceUpdate(index, selectedConditionId) {
		const operator = this.conditionRemainingChoices.find(condition => condition.value === selectedConditionId);
		const fieldData = this.fields[index];
		const newRoleData = {
			fieldName: fieldData.fieldName,
			selectedFieldChoice: fieldData.selectedFieldChoice,
			conditionName: operator.value,
			selectedConditionChoice: [operator]
		}
		this.fields[index] = newRoleData;
		this.fields = [...this.fields];
		this.ruleNameInitiallyOpened = false;
		this.ruleConditionInitiallyOpened = false;
		if(newRoleData.conditionName === this.groupsScopeId) {
			set(this, `groups_${index}`, []);
		}
		this.args.onRoleUpdate(this.fields);
	}

	@action
	onConditionDropDownOpen(selectedRoleName) {
		let rolesData = this.roles.find((role) => role.id == selectedRoleName[0].value);
		if(rolesData.roleType === ROLE_TYPES.admin) {
			this.conditionRemainingChoices = [this.allOperators[0]];
		} else {
			const groupOperatorIndex = this.currentOperators.findIndex(operator => operator.value === this.groupsScopeId);
			const isGroupConditionExist = groupOperatorIndex != -1;
			if(this.args.groups.length > 0) {
				if(!isGroupConditionExist) {
					this.currentOperators.splice(groupOperatorIndex, 0, this.allOperators[2]);
				}
			} else {
				if(isGroupConditionExist) {
					this.currentOperators.splice(groupOperatorIndex, 1);
				}
			}
			this.conditionRemainingChoices = this.currentOperators;
		}
	}

	// remove group in roles when group is removed from member or observer groups section
	@action
	groupsUpdated() {
		this.fields.forEach((field, index) => {
			if(field.selectedGroups) {
				field.selectedGroups = this['groups_'+index];
			}
		});
		this.args.onRoleUpdate(this.fields);       
	}

}
