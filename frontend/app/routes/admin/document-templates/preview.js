import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class AdminDocumentTemplatesPreviewRoute extends Route {
	@service store;

	model(params) {
		return this.store.findRecord('document-template', parseInt(params.document_template_id), { reload: true });
	}

	//TODO: When Ember ng-progress is implemented without jQuery, the below code can be removed.
	@action
	willTransition() {
		return false;
	}

	@action
	didTransition() {
		return false;
	}

	@action
	error() {
		return false;
	}
}
