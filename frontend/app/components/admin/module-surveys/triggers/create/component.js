import Component from '@glimmer/component';

import { next } from '@ember/runloop';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModuleTriggersCreateComponent extends Component {
	@service store;
	@tracked selectedTrigger;
	@tracked isTriggerNewFormModalOpen = false;

	@action
	toggleTriggerNewFormModal() {
		this.isTriggerNewFormModalOpen = true;
		this.selectedTrigger = this.store.createRecord('survey-trigger');
		if (this.args.surveyId) {
			this.selectedTrigger.surveyId = this.args.surveyId;
		}
	}

	@action
	handleOnTriggerModalClose() {
		next(() => {
			if (this.selectedTrigger.isNew) {
				this.selectedTrigger.unloadRecord();
			} else {
				this.selectedTrigger.rollbackAttributes();
			}
			this.isTriggerNewFormModalOpen = false;
		});
	}
}
