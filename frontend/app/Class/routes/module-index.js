import { getOwner } from '@ember/application';
import Route from '@ember/routing/route';

import { inject as service } from '@ember/service';

import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { capitalize } from '@ember/string';
import { pluralize } from 'ember-inflector';

import { openUrl } from 'freshservice/utils/common';
import { setModuleTab } from 'freshservice/utils/set-module-tab';
import { EMPLOYEE_JOURNEY_MODULES } from 'freshservice/constants/module-view';

/**
 * @public
 * @class ModuleIndexRoute
 * @extends {Route}
 * @description - Base class for all the module index routes 															// Ex: /a/problems
 *  - Not used in tickets. Currently used in Problems.
 */
export default class ModuleIndexRoute extends Route {
	@service flashMessages;
	@service currentAccount;

	moduleService = null;

	constructor(options, ...args) {
		assert('ModuleConfig data is mandatory to load module-index route', isPresent(options.moduleConfig));

		super(...args);

		const { moduleConfig, module, abilities, features } = options;

		this.moduleConfig = moduleConfig;
		this.module = module || this.moduleConfig.module;																			// Ex: 'problem'
		this.abilities = abilities;																														// Ex: { view: 'view_problems'}
		this.features = features;																															// Ex: { moduleFeature: 'itil_modules' }

		this.modulePlural = pluralize(this.module);
		this.moduleRoutePrefix = moduleConfig.moduleRoutePrefix || this.modulePlural;					// Ex: 'problems', 'employees.onboarding'
		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`); 
		this.isEmployeeModule = EMPLOYEE_JOURNEY_MODULES.includes(this.module);
	}

	gotoOldPage(transition) {
		transition.abort();
		openUrl(this.modulePlural);
	}

	beforeModel(transition) {

		const moduleCapitalized = capitalize(this.module); 																		// Ex: 'Problem'

		// TODO: This list should ideally come from moduleConfig, but currently has some name conflicts in it.
		const ROUTES = {
			index 		: `${this.moduleRoutePrefix}.index`, 																					// Ex: 'problems.index
			view			: `${this.moduleRoutePrefix}.view`, 																						// Ex: 'problems.view
			viewIndex	: `${this.moduleRoutePrefix}.view.index`, 																			// Ex: 'problems.view.index',
			viewShow	: `${this.moduleRoutePrefix}.view.show`, 																			// Ex: 'problems.view.show',
			show 			: `${this.moduleRoutePrefix}.show`,																				// Ex: 'problems.show
			showIndex		: `${this.moduleRoutePrefix}.show.index`, 																		// Ex: 'problems.show.index
			print			: `${this.moduleRoutePrefix}.show.print`,																					// Ex: 'problems.show.print
			new 			: `${this.moduleRoutePrefix}.new`, 																						// Ex: 'problems.new
			dashboardIndex: 'dashboard.index', 																									// Ex: 'dashboard.index'
		};

		// 1. Redirect to dashboard, if the account does not have base feature
		let hasFeature = this.currentAccount.hasFeature(this.features.moduleFeature);				// Ex: 'itil_modules' for PCR modules

		if(this.features.moduleTempFeature) {
			hasFeature = hasFeature && this.currentAccount.hasTempFeature(this.features.moduleTempFeature);	// Ex: 'onboarding_activity_center' for employee onboarding requests
		}

		if(!hasFeature) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo(ROUTES.dashboardIndex);
			return;
		}

		// 2. Privilege check for new/show is done at new/show route file level
		if (transition?.targetName === ROUTES.show || transition?.targetName === ROUTES.showIndex || transition?.targetName === ROUTES.new || transition?.targetName === ROUTES.print) {
			return;
		}

		// 3. Module List page check
		const moduleVsCurrentUserDataMap = {'onboarding-request': 'isOnboardingInitiator', 'offboarding-request': 'isOffboardingInitiator'};
		const canView = this.isEmployeeModule && this.currentUser[moduleVsCurrentUserDataMap[this.module]]			// user is in initiator group
								|| this.currentUser.hasAbility(this.abilities.view);										// Ex: 'view_problems' for Problem module
		
		if (canView) {
			const listServiceFlagName = `hasEmber${moduleCapitalized}Enabled`;

			// 3.1 Redirect to old list page, if ember list page is not enabled
			// Employee modules are by default ember moduels.
			if (!this.isEmployeeModule && !this.moduleService[listServiceFlagName]) {
				this.gotoOldPage(transition);
				return;
			}

			// 3.2 Ember to ember transition set module tab
			// Handled for ember dashboard to ember list page redirection
			if (transition?.from !== null) {
				setModuleTab(transition.targetName);
			}

			// 3.3 When directly hit `/a/<modulePlural>` redirected to index page
			if(transition?.targetName === ROUTES.index) {
				transition.targetName = ROUTES.viewIndex;
				this.transitionTo(transition.targetName, { queryParams: transition?.to?.queryParams });
				return;
			}

			// 3.4 Clear query hash when default_query->0 to support hidden filter view : Handled for dashboard redirection
			if (+transition.to?.queryParams?.default_query === 0) {
				this.moduleService.clearViewQueryHash?.();
				this.moduleService.clearPageParams?.();

				try {
					let viewName = transition?.to?.params?.view;
					let controller = this.controllerFor(ROUTES.viewShow);
					let view = this.store.peekRecord(this.moduleConfig.moduleViewModel, viewName);

					view && view.rollbackAttributes();
					controller.resetViewQueryParams();

					return this.transitionTo(ROUTES.viewShow, viewName, {
						queryParams: controller.queryParams
							.reduce((prev, cur) => ({ ...prev, [cur]: undefined, default_query: 0 }), {})
					});
				} catch {
					return this.transitionTo(ROUTES.viewShow, this.moduleConfig.defaultView);
				}
			}

			// 3.5 Handled for dashboard redirection: to support pie and bar chart redirection
			if (+transition.to?.queryParams?.default_query === 1) {
				const viewName = transition?.to?.params?.view;

				return this.transitionTo(ROUTES.viewShow, viewName, {
					queryParams: transition?.to?.queryParams
				});
			}

			// 3.6 When directly hit `/a/<modulePlural>/view/my_open` it won't go through index route
			// it directly went to show route, so we manually redirect to index route to check few conditions
			this.transitionTo(ROUTES.view);

		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo(ROUTES.dashboardIndex);
		}
	}
}
