import { getOwner } from '@ember/application';
import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';
import { capitalize } from '@ember/string';

import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { openUrl } from 'freshservice/utils/common';
import { setModuleTab, removeActiveClassFromTopNav } from 'freshservice/utils/set-module-tab';
import { isMkpSupported } from 'freshservice/constants/marketplace-util';
/**
 * @public
 * @class ModuleNewRoute
 * @extends {Route}
 * @description - Base class for all the module new routes (ex: /a/problems/views/:view-id)
 */
export default class ModuleNewRoute extends Route {
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service marketplaceAdapter;
	moduleService = null;

	constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'module data is required to load module new route',
			isPresent(options.module)
		);

		assert(
			'abilities data is required to load module new route',
			isPresent(options.abilities)
		);

		super(...args);

		const { module, abilities } = options;

		this.module = module;										// Ex: 'problem'
		this.modulePlural = pluralize(module); 	// Ex: 'problems'
		this.abilities = abilities;

		this.moduleService = getOwner(this).lookup(`service:${this.modulePlural}`); // Ex: `/services/problems.js`
	}

	beforeModel(transition) {

		if (isMkpSupported(this.module)) this.marketplaceAdapter.clearMkpAdaterProperties();

		// 1. Remove the icon active class from the top nav new icons grid
		removeActiveClassFromTopNav();

		const canCreate = this.currentUser.hasAbility(this.abilities.create);

		// 2. Ability check!
		if (canCreate) {

			// 2.1 Ember? Set tab!
			if(transition?.from) {
				setModuleTab(transition.targetName);
			}

		} else {
			// 3. Abort. Redirect to dashboard!
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo('dashboard.index');
		}

		// 4. Success. Proceed with Ember navigation.!
		return;
	}
}
