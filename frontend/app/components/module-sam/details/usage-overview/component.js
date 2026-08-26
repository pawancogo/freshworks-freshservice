import Component from '@ember/component';
import { computed } from '@ember/object';
import deepMerge from 'deepmerge';

import { deepCloneNestedObject, jsonStringify } from 'freshservice/utils/common';
import { PIE_BASE_CONFIG, PIE_DISABLED_CONFIG } from 'freshservice/constants/chart-constants';
import { USAGE_OVERVIEW_CONFIG, USAGE_ACTIVE_OVERVIEW_CONFIG, USER_VIEW_USAGE_PERCENTAGE } from 'freshservice/constants/sam/sam-constants';

import { inject as service } from '@ember/service';
import translatePaths from 'freshservice/utils/translate-path-value';

const {
	reads
} = computed;

export default Component.extend({
	intl: service(),

	classNames: ['usage-overview-container summary-sections'],

	showUsageDetails: reads('data'),

	activeUsers: reads('data.active'),

	lowUsageUsers: reads('data.low_usage'),

	noUsageUsers: reads('data.no_usage'),

	noDataUsers: reads('data.no_usage_data'),

	init() {
		this._super(...arguments);

		translatePaths(USAGE_OVERVIEW_CONFIG, this.intl);
	},

	totalUsers: computed('data', function () {
		return this.noDataUsers + this.noUsageUsers + this.lowUsageUsers + this.activeUsers;
	}),

	usageData: computed('totalUsers', function () {
		let data = undefined;

		if (this.totalUsers) {
			data = [{
				name: this.get('intl').t('fs.ams.states.active'),
				redirectToView: 'active',
				y: this.activeUsers ? this.activeUsers : null
			}, {
				name: this.get('intl').t('fs.applications.list.status_map.low_usage_users'),
				redirectToView: 'low_usage',
				y: this.lowUsageUsers ? this.lowUsageUsers : null
			}, {
				name: this.get('intl').t('fs.applications.list.status_map.inactive_users'),
				redirectToView: 'no_usage',
				y: this.noUsageUsers ? this.noUsageUsers : null
			},  {
				name: this.get('intl').t('fs.applications.list.status_map.no_usage_users'),
				redirectToView: 'no_usage_data',
				y: this.noDataUsers ? this.noDataUsers : null
			}]
		}

		return [{
			data: data
		}];
	}),

	chartConfig: computed('totalUsers', function () {
		let chartConfig = this.totalUsers
		? deepCloneNestedObject(PIE_BASE_CONFIG)
		: deepCloneNestedObject(PIE_DISABLED_CONFIG);

		chartConfig = deepMerge(chartConfig, USAGE_OVERVIEW_CONFIG);

		chartConfig.tooltip.formatter = function () {
            return `<span class="usage-tooltip"> ${this.point.name} </span></br> ${Math.round(this.percentage)}%`;
		}

		if (this.totalUsers) {
			chartConfig.title.text = this.totalUsers;

			chartConfig = deepMerge(chartConfig, USAGE_ACTIVE_OVERVIEW_CONFIG);

			chartConfig.plotOptions.pie.events = {
				click: (event) => {
					let filter = null;
					if ( USER_VIEW_USAGE_PERCENTAGE[event.point.redirectToView] ) {
						filter = jsonStringify([USER_VIEW_USAGE_PERCENTAGE[event.point.redirectToView]]);
					}
					this.navigateToUserView({
						page: 1,
						per_page:20,
						view_name: event.point.redirectToView,
						filter: filter
					});
				}
			}
		}

		return chartConfig;
	})
});
