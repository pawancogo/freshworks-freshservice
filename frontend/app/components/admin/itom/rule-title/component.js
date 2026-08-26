import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action} from '@ember/object';
import { inject as service } from '@ember/service';
import { ALERT_RULE_FORM_TITLE } from 'freshservice/constants/ams/alert-rule';
import translatePaths from 'freshservice/utils/translate-path-value';
/*
  Desc: Modal window for creating and editing Name and Description of Alert Rule
*/
export default class RuleTitle extends Component{
	@service intl;
	
	@tracked clonedModel= null;

    constructor() {
		super(...arguments);
		this.translateFormSchema();
		this.cloneModel.perform();
	}


	translateFormSchema() {
		translatePaths(ALERT_RULE_FORM_TITLE, this.intl);
		this.formSchema = ALERT_RULE_FORM_TITLE;
	}


    @(task(function* () {
		let clone = yield this.args.modelSchema.copy();
		this.clonedModel = clone;
	}).drop()) cloneModel;

	@action
	onSave(model) {
		if (model.validations && model.validations.isValid) {
			this.args.modelSchema.name  = this.clonedModel.name;
			this.args.modelSchema.description = this.clonedModel.description;
			this.args.onSave();
		}
	}

	willDestroy() {
		this.clonedModel.deleteRecord();
	}
}

