import Controller from '@ember/controller';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

export default class CatalogRequestItemShowController extends Controller {
	@service router;
	@service intl;
	@service currentUser;

	queryParams = ['preview'];
	preview = null;

	//ITSM and ESM using model.workspaceId
	get workspaceIdForMarketplace() {
		return this.model?.workspaceId;
	}

	get breadcrumbs() {
		return [
			{
			  title: this.intl.t("fs.modules.Tickets"),
			  testId: "tickets-title",
			  linkToPjax: {
				transitionTo: {
				  name: "tickets.index"
				}
			  }
			},
			{
				title: this.intl.t("fs.common.breadcrumbs.service_request"),
				testId: "service-request-breadcrumb",
				linkToPjax: {
					transitionTo: {
						name: "catalog.request-items"
					}
				}
			},
			{
				title: unEscapeSpecialChars(this.model?.name),
				testId: "request-item-title",
			}
		];
	}

	@action
	onSaveSRCallback(sr) {
		this.router.transitionTo('tickets.show.index', sr.id);
	}

	@action
	onCancel() {
		if(this.preview) {
			window.close();
		}
	}
}
