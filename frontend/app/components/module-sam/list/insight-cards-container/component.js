import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import {jsonStringify, openUrl} from 'freshservice/utils/common';
import { DEFAULT_CARD_FILTER } from 'freshservice/constants/sam/list-filter';
import {
	DISCOVERED,
	SAAS_MANAGEMENT_BASE_URL, SYNC_STATUS_TAB,
} from 'freshservice/constants/sam/sam-constants';


const DEFAULT_POLL_TIME = 1000 * 60 * 5;

export default class ModuleSamListInsightCardsContainerInsightCardsContainerComponent extends Component {
	@service fetch;
	@service intl;
	@service currentAccount;
	@service flashMessages;
	@service simplePoll;


	pollInstance = null;

	cardsMeta = {
		carouselSize: {
			discoveryStatus: 3, savingsTab: 2, syncOverview: 2,
		}, showMapping: {
			'discoveryStatus': {
				0: [0, 1], 1: [1, 3], 2: [3, 5],
			}, 'savingsTab': {
				0: [0, 1], 1: [1, 2],
			}, 'syncOverview': {
				0: [0, 1], 1: [1, 2],
			},
		},
	};
	@(task(function* () {
		let response;
		try {
			response = yield this.fetch.request('saas-discovery/overview', {
				method: 'GET',
			});
		} catch (e) {
			this.flashMessages.danger(this.intl.t(
					'fs.applications.new_insights.errors.trouble_fetching_sync_overview'));
		}
		const {
			status_count: {
				incomplete = 0,
				in_progress = 0,
				failed = 0,
			} = {},
		} = response?.meta || {};
		const unsuccessful = incomplete + failed;
		const linkedImagesList = response?.overview?.map((integration) => ({
			...integration,
			link_url: `${SAAS_MANAGEMENT_BASE_URL}?status=${integration.overall_status.toLowerCase()}&integration=${integration.integration_id}${SYNC_STATUS_TAB}`,
		}));
		const result = [
			{
				icon: 'in-progress',
				status: this.intl.t('fs.common.in-progress'),
				totalIntegrations: in_progress,
				images: linkedImagesList?.filter(
						(image) => image.overall_status.toLowerCase() === 'in_progress').
						slice(0, 3),
			}, {
				icon: 'collab-warning',
				status: this.intl.t('fs.common.unsuccessful'),
				totalIntegrations: unsuccessful,
				images: linkedImagesList?.filter(
						(image) => image.overall_status.toLowerCase() !== 'in_progress').
						slice(0, 3),
			}];
		return yield result;
	}).restartable()) getSyncOverview;

	@(task(function* ({ discovered = 0, managed = 0, in_review = 0 }) {
		let response;
		try {
			response = yield this.fetch.request('applications/saas-app-stats', {
				method: 'GET',
			});
		} catch (e) {
			this.flashMessages.danger(
					this.intl.t('fs.applications.new_insights.errors.trouble_fetching_app_status'));
		}
		let result = [
			{
				key: this.intl.t('fs.applications.list.status_map.discovered'),
				value: discovered,
			}, {
				key: this.intl.t('fs.applications.list.status_map.managed'),
				value: managed,
			}, {
				key: this.intl.t('fs.applications.list.status_map.in_review'),
				value: in_review,
			}, {
				key: this.intl.t('fs.common.apps'),
				value: (response?.total_apps || 0),
				tooltipText: this.intl.t(
						'fs.applications.new_insights.tooltip.unique_app_count'),
			}, {
				key: this.intl.t('fs.common.Users'),
				value: (response?.total_users || 0),
				tooltipText: this.intl.t(
						'fs.applications.new_insights.tooltip.unique_users_count'),
			}];
		return yield result;
	}).drop()) getDiscoverStatusInfo;
	@(task(function* (meta) {
		const currencySymbol = this.currentAccount.currencySymbol || '$';
		const current_spend = meta.current_spend || 0;
		const potential_savings = meta.potential_savings || 0;
		const savingsPercentage = current_spend > 0 ? Math.round(
				100 * potential_savings / current_spend) : 0;

		const result = [
			{
				spendingDelta: `${currencySymbol} ${potential_savings}`,
				inPercent: savingsPercentage,
				showPercentDelta: true,
				isNegative: false,
				againstSpendOf: this.intl.t(
						'fs.applications.new_insights.of_current_spend'),
			}, {
				spendingDelta: `${currencySymbol} ${current_spend}`,
				inPercent: 0,
				showPercentDelta: false,
				isNegative: true,
				againstSpendOf: this.intl.t(
						'fs.applications.new_insights.from_last_month'),
			}];
		return yield result;
	}).drop()) getSpendsInfo;

	get discoveryStatusResults() {
		return this.getDiscoverStatusInfo.last?.value || [];
	}

	get savingsTabResults() {
		return this.getSpendsInfo.last?.value || [];
	}

	get syncOverviewResults() {
		return this.getSyncOverview.last?.value || [];
	}

	willDestroy() {
		super.willDestroy();
		this.getSyncOverview.cancelAll();
		this.getDiscoverStatusInfo.cancelAll();
		this.getSpendsInfo.cancelAll();
		if(this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
	}

	initPoll() {
		if(this.pollInstance) this.simplePoll.stopPolling(this.pollInstance);
		const _poll_instance = this.simplePoll.startPolling(
				() => this.getSyncOverview.perform(), DEFAULT_POLL_TIME, null);
		this.pollInstance = _poll_instance;
	}

	@action initData() {
		this.getDiscoverStatusInfo.perform(this.args.meta);
		if (this.args.hasProductDirectoryIntegration) {
			if (this.args.viewContractPermission) {
				this.getSpendsInfo.perform(this.args.meta);
			}
			try {
				this.initPoll();
			} catch (e) {
				this.flashMessages.danger(this.intl.t(
						'fs.applications.new_insights.errors.trouble_getting_latest_data'));
			}
		}
	}

	@action handleFooterButtonClicked(type) {
		switch (type) {
			case 'discoveryStatus':
				this.args.dashboardCardFilter(jsonStringify([DEFAULT_CARD_FILTER]),
						DISCOVERED);
				break;
			case 'savingsTab':
				this.args.toggleInsightModal();
				break;
			case 'syncOverview':
				openUrl('saas_management', null, false, 'sync_status');
				break;
		}
	}

}
