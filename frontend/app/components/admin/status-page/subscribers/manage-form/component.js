import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';

import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import {
	clearSelectAllRecord,
	buildStatusPageBreadcrumbs,
	transitionToStatusPageRoute,
	getCurrentStatusPage,
	getStatusPageIdFromRoute
} from 'freshservice/utils/modules/status-page/common';
import { getAttrForLink, getStickyTopOffset } from 'freshservice/utils/common';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { SIDEBAR_CONTEN_OLD } from 'freshservice/constants/admin/status-page/subscriber';

export default class AdminStatusSubscribersManageFormComponent extends Component {

	adminHomeUrl = ADMIN_ROUTE;

	@service router;
	@service store;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@tracked serviceComponentModel = [];
	@tracked showError = false;
	@tracked isPageLoaded = false;
	@tracked subscriberName;
	@tracked statusPageId = null;

	@reads('args.model') model;
	@reads('router.currentRoute.name') currentRouteName;

	get breadcrumbs() {
		return buildStatusPageBreadcrumbs('SUBSCRIBER_FORM', this.currentRouteName, this.intl, {
			dynamicTitle: this.title,
			workspaceId: this.currentAccount.currentWorkspaceId,
			statusPageId: this.statusPageId
		});
	}

	get isSubmitDisabled() {
		return !this.model.hasDirtyAttributes || !this.serviceComponentModel?.length;
	}

	get title() {
		return this.args.isNew ? this.intl.t('fs.status_page.subscribers.new.title') : this.subscriberName;
	}

	get addServicesLink() {
		const prefix = `/${workspaceUrlPrefix(true)}`;
		const route = `/a/admin/status-pages/${this.statusPageId}/manage/services`;
		return getAttrForLink(`${prefix}${route}`, 'add-service-link');
	}

	get canShowAlertBanner() {
		return this.args.isNew && this.args.statusPage.private;
	}

	get sidebar() {
		return SIDEBAR_CONTEN_OLD;
	}
	// To adjust the sticky header offset from the top of the page content area.
	get stickyHeaderTop() {
		// getStickyTopOffset gives the offset top height based on fixed banner elements
		return window.mode === 'modern-ui' ? getStickyTopOffset() : 64;
	}

	get statusPageRoutes() {
		return STATUS_PAGES_ROUTES;
	}

	@(task(function* (model) {
		let { validations } = yield model.validate();
		this.showError = !validations.isValid;
		if (validations.isValid && model.hasDirtyAttributes) {
			yield model.save(
			{
				adapterOptions: {
					statusPageId: this.statusPageId
				}
			})
				.then(this.onSuccess.bind(this))
				.catch(this.onFailure.bind(this));
		}
	}).drop()) saveModel;

	@task(function* () {
		const currentStatusPage = this.args.statusPage || getCurrentStatusPage(this.store, this.router);
		if (!currentStatusPage) {
			console.error('Status page not found');
			return;
		}
		const statusPageComponents = yield currentStatusPage.components;
		this.statusPageId = currentStatusPage.id;
		set(this, 'serviceComponentModel', statusPageComponents);
		this.isPageLoaded = true;
	}) loadStatusPageComponents;

	constructor() {
		super(...arguments);
		this.statusPageId = this.args.statusPage?.id || getStatusPageIdFromRoute(this.router);
		this.subscriberName = this.model.email;
	}

	onSuccess() {
		this.routeToSubscribersList(null, () => {
			const successMessage = this.args.isNew ? "fs.status_page.subscribers.new.success" : "fs.status_page.subscribers.edit.success";
			this.flashMessages.success(this.intl.t(successMessage));
		});
	}

	onFailure(resp) {
		let errorMessage = this.intl.t('fs.errors.something_went_wrong');
		const validationError = resp.errors?.[0]?.detail;
		if(validationError) {
			errorMessage = this.intl.t(`fs.status_page.subscribers.new.errors.${validationError.field}.${validationError.code}`);
		}
		this.flashMessages.danger(errorMessage);
	}

	@action
	routeToSubscribersList(_event,callBack) {
		this.store.unloadRecord(this.model);
		transitionToStatusPageRoute(this.router, this.statusPageRoutes.SUBSCRIBERS_INDEX).then(function() {
			callBack?.();
		});
	}

	@action
	didInsert() {
		this.loadStatusPageComponents.perform();
	}


	@action
	onSelect(model, isSelected, selectedServices) {
		set(this.model, 'subscribedServices', [...selectedServices]);
		this.model.send('becomeDirty');
	}

	// TODO: SP: Check and Remove this
	@action
	didInsertEmptyState() {
		document.getElementsByClassName('add-service-link')[0].addEventListener('click', this.routeToManageServices);
	}

	@action
	routeToManageServices() {
		transitionToStatusPageRoute(this.router, this.statusPageRoutes.MANAGE);
	}

	// TODO: SP: Check and Remove this
	willDestroy() {
		super.willDestroy(...arguments);
		document.getElementsByClassName('add-service-link')[0]?.removeEventListener('click', this.routeToManageServices);
		clearSelectAllRecord(this.store);
	}

}
