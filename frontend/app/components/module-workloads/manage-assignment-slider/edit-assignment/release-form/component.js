import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { WLM_FORM_PROPERTIES } from 'freshservice/constants/workload';
export default class ModuleWorkloadsManageAssignmentSliderEditAssignmentReleaseFormComponent extends Component {

	@service store;

	@tracked formFields;

	planProperties = WLM_FORM_PROPERTIES.planProperties;
	entityDetailsFields = WLM_FORM_PROPERTIES[this.args.assignment.entityName].details;

	@action
	setFormFields() {
		this.formFields = this.store.peekAll('release-form-field');
	}

}
