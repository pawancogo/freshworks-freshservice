import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { storageFor } from "ember-local-storage";
import { inject as service } from '@ember/service';
import { WLM_FORM_PROPERTIES } from 'freshservice/constants/workload';


export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentProblemFormComponent extends Component {
	@storageFor("workload") workLoadStorage;
	@service store;
	@service currentUser;

	@tracked formFields;
	planProperties = WLM_FORM_PROPERTIES.planProperties;
	entityDetailsFields = WLM_FORM_PROPERTIES[this.args.assignment.entityName].details;

	get groupAgentList() {
		return [
			{ name: 'groupId', label: "fs.common.groups" },
			{ name: 'agentId', label: "fs.modules.Agent" }
		];
	}

	get detailsFieldsList() {
		return this.formFields.filter(field => {
			if (!this.args.applyBusinessRules(this.entityDetailsFields, field, 'hidden')) {
				return field;
			}
		});
	}

	get timezoneToggleState() {
		return !this.workLoadStorage.get('optOutAgentTimezone').includes(this.currentUser.userId);
	}
	get showBanner() {
		let agentId = this.args.modelSchema.agentId;
		return agentId === "-1" || !agentId ? false : true;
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
		else if (field.choices.length) {
			return 'dropdown';
		}
		else {
			return 'text';
		}
	}

	@action
	getChoices(field) {
		let choices = [];
		let groups = [];
		if (field === 'groupId') {
			groups = this.store.peekAll('group');
			choices = groups.map(group => { return { id: group.id, name: group.name } });
		}
		else if (field === 'agentId') {
			choices = this.args.agentOptions;
		}
		choices = [{ id: '-1', name: '...' }, ...choices];
		return choices;
	}

	@action
	setFormFields() {
		this.formFields = this.store.peekAll('problem-form-field');
	}

}
