
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class AdminDocumentTemplatesEditRoute extends Route {
	@service store;

	model(params) {
		return this.store.findRecord('document-template', parseInt(params.document_template_id), { reload: true });
	}
}
