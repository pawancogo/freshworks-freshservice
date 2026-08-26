import Component from '@glimmer/component';

export default class JiraDefaultFields extends Component {
	get formFieldValues() {
			return this.args.formFieldValues;
	}

	get jiraModel() {
		return this.args.jiraModel;
	}

	get jiraFormErrors() {
		return this.args.jiraFormErrors;
	}

	get onUpdateField() {
		return this.args.onUpdateField;
	}

	get onSearchAssignee() {
		return this.args.onSearchAssignee;
	}
}