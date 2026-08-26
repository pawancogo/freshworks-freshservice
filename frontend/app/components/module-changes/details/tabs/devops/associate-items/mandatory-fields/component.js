import Component from '@glimmer/component';
import { APP_MAP } from 'freshservice/constants/devops';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class MandatoryFieldsComponent extends Component {
	@tracked defaultOptions;

	constructor() {
		super(...arguments);
		this.getDefaultOptions();
	}

	get mandatoryFields() {
		return APP_MAP[this.args.formModel.app.application_id].mandatoryFields;
	}

	@action
	onFieldChange(obj, field, val) {
		set(obj, field, val);
		this.args.onFieldChange?.();
	}

	@action
	getDefaultOptions() {
		this.defaultOptions = JSON.parse(localStorage.getItem('devops-association-options'))?.[this.args.formModel.app.application_id]?.[this.args.orgName] || {};
	}

}
