import Controller from '@ember/controller';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { getStickyTopOffset } from 'freshservice/utils/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const DEFAULT_STICKY_TOP = 64;
const QUICK_ACTIONS_HEIGHT = 78;
export default class CatalogRequestItemsController extends Controller {
	@service router;
	@service intl;
	@service currentAccount;

	queryParams = ['category', 'search'];

	category = null;
	search   = null;
	@tracked selectedWorkspace = null;

	constructor() {
		super(...arguments);
	}

	get stickyTop() {
		if(this.canRenderQuickActions) {
			return getStickyTopOffset(DEFAULT_STICKY_TOP+QUICK_ACTIONS_HEIGHT);
		}
		return getStickyTopOffset(DEFAULT_STICKY_TOP);
	}

	get stickyQuickActionsTop() {
		return getStickyTopOffset(DEFAULT_STICKY_TOP);
	}

	get isCategoryHierarchyAllowed() {
		return this.currentAccount.hasTempFeature('itsm_category_hierarchy');
	}

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.modules.Tickets"),
			  testId: 'tickets-title',
			  linkToPjax: {
				transitionTo: {
				  name: "tickets.index",
				},
			  },
			},
			{
				title: this.intl.t("fs.common.breadcrumbs.service_request"),
				testId: "service-request-breadcrumb"
			}
		];
	}

	@action
	updateRouteSearchTerm(term) {
		set(this, 'search', term ? term : null);
	}

	@action
	clearRouteCategory() {
		set(this, 'category', null);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get canRenderQuickActions() {
		return false;
	}

	get workspaceSearchUrl() {
		return '/search/autocomplete/workspaces?state=active';
	}

	@action
	onWorkspaceChange(model, property, value) {
		this.selectedWorkspace = value;
	}
	willDestroy() {
		super.willDestroy(...arguments);
	}

}
