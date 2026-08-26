/* eslint-disable ember/no-controller-access-in-routes */

import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';
import { setModuleTab } from 'freshservice/utils/set-module-tab';

import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';

const RouteByPassManageTicketsPrivilege= ['tickets.new', 'tickets.show.index'];
export default class TicketsIndexRoute extends Route {
	@service store;
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service('tickets') ticketsService;
	@service workspaces;

	mimErrorTransition(transition) {
		let authorizeText = this.intl.t('fs.errors.not_allowed');
		this.flashMessages.danger(authorizeText);
		transition.abort();
		this.transitionTo('dashboard.show', 'default');
	}

	beforeModel(transition) {
		// Ability check for the index route
		if (!this.currentUser.hasAbility('manage_tickets') && !RouteByPassManageTicketsPrivilege.includes(transition.targetName)) {

			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo('dashboard.index')
			return;
		}

		if ((transition?.targetName.indexOf('tickets.board') !== -1) || (transition?.targetName.indexOf('tickets.show.print') !== -1)) {
			return;
		}

		if (transition?.targetName === "tickets.show.index") {
			return;
		}

		// Ember to ember transition set module tab
		// Handled for ember dashboard to ember list page redirection
		if(transition?.from !== null || window.selected_tab?.length === 0) {
			setModuleTab(transition.targetName);
		}

		// when directly hit /a/tickets redirected to index page
		if(transition?.targetName === 'tickets.index') {
			transition.targetName = EMBER_ROUTES.tickets.index.name;
			this.transitionTo(transition.targetName, { queryParams: transition?.to?.queryParams });
			return;
		}

		// Clear query hash when default_query->0 to support hidden filter view : Handled for dashboard redirection
		if(+transition.to?.queryParams?.default_query === 0) {
			this.ticketsService.clearViewQueryHash();
			this.ticketsService.clearPageParams();
			try {
				let viewName = transition?.to?.params?.view;
				let controller = this.controllerFor(MODULE_CONFIG.viewRoute);
				let view = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, viewName);
				view && view.rollbackAttributes();
				controller.resetViewQueryParams();
				return this.transitionTo(MODULE_CONFIG.viewRoute, viewName, {
					queryParams: controller.queryParams.reduce((prev, cur) => ({ ...prev, [cur]: undefined, default_query: 0 }), {})
				});
			} catch {
				return this.transitionTo(MODULE_CONFIG.viewRoute, MODULE_CONFIG.defaultView);
			}
		}

		// Handled for dashboard redirection: to support pie and bar chart redirection
		if(+transition.to?.queryParams?.default_query === 1) {
			let viewName = transition?.to?.params?.view;
			return this.transitionTo(MODULE_CONFIG.viewRoute, viewName, { queryParams: transition?.to?.queryParams });
		}

		if (transition.targetName === "tickets.new") {
			this.transitionTo('tickets.new');
			return;
		} else if (transition.targetName === "tickets.major-incident.new") {
			if (this.currentAccount.hasFeature('major_incident')) {
				if (this.workspaces.isMultiWsMode) {
					this.mimErrorTransition(transition);
					return;
				} else {
					this.transitionTo('tickets.major-incident.new');
					return;
				}
			} else {
				this.mimErrorTransition(transition);
				return;
			}
		} else if (transition.targetName === "tickets.show.post-incident-report.new" || transition.targetName === "tickets.show.post-incident-report.show" || transition.targetName === "tickets.show.post-incident-report.edit") {
			return;
		} else {
			this.transitionTo('tickets.view');
		}
	}
}
