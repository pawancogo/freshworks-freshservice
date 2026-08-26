import Component from '@glimmer/component';

import { action } from '@ember/object';
import { storageFor } from "ember-local-storage";
import { inject as service } from '@ember/service';
import { AGENT_MAPPING } from 'freshservice/constants/workload';
import { MAJOR_INCIDENT } from 'freshservice/constants/tickets/details';
import { TCPR_MODULES } from 'freshservice/constants/workload-admin-settings';
import { fetchGroups } from 'freshservice/constants/common/form-callbacks/common';

export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentDetailsSectionComponent extends Component {

	@service store;
	@service currentUser;
  @service currentAccount;
  @service agentsGroups;
	@service('workload') workloadService;

	@storageFor('workload') workLoadStorage;

	get groupAgentList() {
		let agentGroupList = [];
		agentGroupList = this.checkBusinessRules('group_id', agentGroupList, { name: 'groupId', label: "fs.common.groups" });
		agentGroupList = this.checkBusinessRules('responder_id', agentGroupList, { name: 'agentId', label: "fs.modules.Agent" });
		return agentGroupList;
	}

	get detailsFieldsList() {

		let filteredFormFields = this.args.formFields.filter(field => {
			if (!this.args.applyBusinessRules(this.args.entityDetailsFields, field, 'hidden')) {
				return field;
			}
		})
		if (this.args.assignment.entityName === 'ticket') {
			filteredFormFields.push({ 'name': 'due_by', choices: [] })
		}
		return filteredFormFields;
	}

	get timezoneToggleState() {
		return !this.workLoadStorage.get('optOutAgentTimezone').includes(this.currentUser.userId);
	}
	get showBanner() {
		let agentId = this.args.modelSchema[this.args.agentKey];
		return agentId === "-1" || !agentId ? false : true;
	}

	/**
		 * determines whether a field needs to be shown based on business rules
		 * @param {object} field Model field
		 * @param {[]} list fields to be shown
		 * @return {[]} updated field list
	 */
	checkBusinessRules(field, list, editFormField) {
		let formField = this.args.brFormFields.find(brField => brField.name === field);
		if (!formField?.hidden) {
			list = [...list, editFormField];
		}
		return list;
	}

	/**
	 * gets the agents who are part of the group from business rule choices
	 * @param {[]} brList business rule agent choices
	 * @return {[]} filtered agents from business rules
	*/
	getIntersection(brList) {
		let brListUsersId = brList.getChoices.map(user => user.id);
		return this.args.agentOptions.filter(user => brListUsersId.includes(user.id));
	}

	/**
		 * provides the value path for dropdown
		 * @param {{}} field Model field
		 * @return {string} the value path for the field
		*/
	getValuePath(field) {
		return field.name === 'ticket_type' ? 'value' : 'id';
	}

	/**
	 * identifies the type of model field
	 * @param {{}} field Model field
	 * @return {string} Type of field
	*/
	fieldType(field) {
		if (field.name.includes('date') || field.name === 'due_by') {
			return 'date';
		}
		else if (field.choices.length || field.name === 'workspace_id') {
			return 'dropdown';
		}
		else {
			return 'text';
		}
	}

	@action
	getAgentGroupKey(itemName) {

		return this.args.assignment.entityName in AGENT_MAPPING ? AGENT_MAPPING[this.args.assignment.entityName][itemName] : itemName
	}

	@action
	getChoices(field) {
		let choices = [];
		let brList = [];
		if (field === 'groupId') {
			choices = fetchGroups({ agentsGroups: this.agentsGroups }, this.args.assignment.workspaceId)
			brList = this.args.brFormFields?.find(formField => formField.name === 'group_id');
			if (brList) {
				choices = brList.getChoices;
			}
		}
		else if (field === 'agentId') {
			choices = this.args.agentOptions;
			brList = this.args.brFormFields?.find(formField => formField.name === 'responder_id');
			if (brList) {
				choices = this.getIntersection(brList);
			}
		}
		choices = [{ id: '-1', value: '...' }, ...choices];
		return choices;
	}

	@action
	getChoicesFromBR(field) {
		if(field.name === 'ticket_type' && this.args.modelSchema.type !== MAJOR_INCIDENT) {
			field.choices = field.choices.filter((ticketType)=> ticketType.value !== MAJOR_INCIDENT)
		}
		if (this.args.assignment.entityName === 'task' && field.name === 'workspace_id') {
			let entityType = this.workloadService.allowedEntities.filter((entity) => { return TCPR_MODULES.includes(entity) })[0];
			return this.store.peekAll(`${entityType}-form-field`).findBy('name', 'workspace_id').choices;
		}
		let businessRuleSetField = this.args.brFormFields?.find(brField => brField.name === field.name);
		return businessRuleSetField && businessRuleSetField.getChoices ? businessRuleSetField.getChoices : field.choices;
	}

	@action
	showErroMessage(fieldName) {
		let condition = false;
		this.args.validationFailures?.forEach(failure => {
			if (fieldName === 'agentId' && failure.attribute === 'responderId') {
				fieldName = 'responderId';
			}
			if (failure.attribute === fieldName) {
				condition = true
			}
		});
		return condition;
	}
}
