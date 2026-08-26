import Route from '@ember/routing/route';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import CustomField from 'freshservice/models/fragments/sam/custom-field';
import defineCustomModel from 'freshservice/utils/define-custom-model';

export default class ShowRoute extends Route {
	@service store;

	model() {
		return defineCustomModel({
			fieldsModelName: 'application-field',
			customModel: CustomField
		}, this.store);
	}

	deactivate() {
		this.controller.set('userListRes', null);
		this.controller.set('userViewName', null);
		this.controller.set('fetchedUserData', false);
	}

	@action
	refreshCurrentModel() {
		return this.refresh();
	}

}
