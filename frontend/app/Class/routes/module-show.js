import Route from '@ember/routing/route';

import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { capitalize } from '@ember/string';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { openUrl, getShowPageRoute } from 'freshservice/utils/common';

import { setModuleTab } from 'freshservice/utils/set-module-tab';
import { handleRouteFailure } from 'freshservice/utils/tcpr/details';
import { isMkpSupported } from 'freshservice/constants/marketplace-util';

/**
 * @public
 * @class ModuleShowRoute
 * @extends {Route}
 * @description - Base class for all the module show routes (ex: /a/problems/:id)
 */
const includeMap = {
	problem: 'requester,stats',
	change: 'requester,stats',
	release: 'requester'
};

export default class ModuleShowRoute extends Route {
	@service intl;
	@service store;
	@service router;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service('sockets.tcpr-details-rts-setup') rtsSetup;
	@service marketplaceAdapter;

	moduleService = null;

	constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load module show route',
			isPresent(options.moduleConfig)
		);

		assert(
			'module data is required to load module show route',
			isPresent(options.module)
		);

		assert(
			'abilities data is required to load module show route',
			isPresent(options.abilities)
		);

		super(...args);

		const { module, moduleConfig, abilities } = options;

		this.module = module;										// Ex: 'problem'
		this.moduleConfig = moduleConfig;
		this.abilities = abilities;

		this.moduleService = getOwner(this).lookup(`service:${this.moduleConfig.modulePlural}`); // Ex: `/services/problems.js`
	}

	beforeModel(transition) {

		if (isMkpSupported(this.module)) this.marketplaceAdapter.clearMkpAdaterProperties();

		const canView = this.currentUser.hasAbility(this.abilities.view);

		// 1. No Ability. Redirect to dashboard!
		if (!canView) {
			this.flashMessages.info(this.intl.t('fs.errors.generic_error'));
			transition.abort();
			this.router.transitionTo('dashboard.index');
			return;
		}

		// 2. Ember? Set tab!
		if(transition?.from) {
			setModuleTab(transition.targetName);
		}

		// Success! Proceed with Ember navigation.!
		return;
	}

	model(params, transition) {
		const entityId = params[`${this.module}_id`];

		return this.store.findRecord(this.module, entityId, {
			include: includeMap[this.module],
			reload: true
		})
		.catch(e => {
			this.rtsSetup.closeRTSConnection(true);

			handleRouteFailure(e, transition, {
				module: this.moduleConfig.modulePlural,
				flashMessages: this.flashMessages,
				intl: this.intl,
				currentUser: this.currentUser,
				router: this.router
			});
		});
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('current_tab', null);
			controller.set('editor', null);
		}
	}
}
