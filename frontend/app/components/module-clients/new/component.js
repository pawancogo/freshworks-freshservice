import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class ModuleClientsNewComponent extends Component {
	@service router;
    @service intl;

    get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.Clients"),
			  testId: 'module-clients-title',
			  linkToPjax: {
				transitionTo: {
				  name: "clients.view.index",
				},
			  },
			},
			{
				title: this.intl.t("fs.clients.create_client"),
				testId: 'module-clients-create-client'
			}
		];
	}

	@action
	cancelForm() {
		this.router.transitionTo('clients.view');
	}

	@action
	closeAction({ displayId }) {
		this.router.transitionTo('clients.show', displayId);
	}
}
