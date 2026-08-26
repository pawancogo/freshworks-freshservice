import Route from '@ember/routing/route';
import { run } from '@ember/runloop';
import { storageFor } from 'ember-local-storage';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';

export default class WorkloadsIndexRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service router;
	@service('workload') workloadService;

	@storageFor('workload') workloadLocalStorage;

	queryParams = {
		date: {
			refreshModel: true
		},
		effort_view: {
			refreshModel: true
		},
		page: {
			refreshModel: true
		},
		entity_filters: {
			refreshModel: true
		},
		filter: {
			refreshModel: true
		},
		group_ids: {
			refreshModel: true
		},
		user_ids: {
			refreshModel: true
		},
		project_ids: {
			refreshModel: true
		}
	};

	get canManageOwnWorkload() {
		return this.currentUser.hasAbilities(['manage_tickets', 'view_problems', 'view_changes', 'view_releases', 'view_projects'])
	}

	async beforeModel(transition) {
		try {
			const WORKLOAD_ACCESSIBLE_PLANS = ['Enterprise', 'Pro'];
			let workloadConfiguration = await this.workloadService.hasWorkloadConfigEnabled();
			let isFeatureEnabled = this.currentAccount.hasFeature('workload_management');
			if (!(isFeatureEnabled && this.canManageOwnWorkload && WORKLOAD_ACCESSIBLE_PLANS.includes(this.currentAccount.subscription.subscription_plan) && workloadConfiguration.enabled)) {
				this.abortTransition(transition);
			}
			else {
				await this.dynamicImportDHTMLX(transition);
			}
		}
		catch {
			this.abortTransition(transition);
		}
	}

	//! TODO Change to urlSearchParams
	model(params) {
		// read local storage value
		params.effort_view = params.effort_view || this.workloadLocalStorage.get('effortView');
		let hasAvailableHourViewSelected = ['available_hours', 'available_hours_percent'].includes(params.effort_view);
		// in case available hours views are selected reset the entity filters
		params.entity_filters = hasAvailableHourViewSelected ? this.workloadService.allowedEntities.join(',') : (params.entity_filters || this.workloadLocalStorage.get('entityFilters') || '');
		return params;
	}

	async dynamicImportDHTMLX(transition) {
		try {
			await import('dhtmlx-scheduler');
		}
		catch {
			this.abortTransition(transition);
		}
	}
	/**
	 * @param {object} transition
	 * @return {}
	*/
	abortTransition(transition) {
		this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		transition.abort();
		run.later(() => openUrl('dashboard'), 1000);
		return;
	}

}
