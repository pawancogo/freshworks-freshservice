import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import TimeUtil from "freshservice/utils/time-util";
import { AMS_NAMESPACE } from 'freshservice/constants/ams/common';
import { AUTOMATED_GROUPING, FREDDY_INSIGHTS_DEMO } from 'freshservice/constants/ams/alert-rule';

export default class AdminItomAlertConfigurationComponent extends Component {

	wsUrlPrefix = null;
	freddyInsightsURLs = FREDDY_INSIGHTS_DEMO;

	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service moment;

	@tracked alertIntelligence;
	@tracked isFreddyInsightsAvailable = false;
	@tracked disableAutomatedGroupingModal = false;
	@tracked freddyInsights = {};

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.alert_intelligence.alert_grouping"),
				testId: "alert-intelligence-alert_grouping"
			}
		];
	}

	constructor() {
		super(...arguments);
		this.wsUrlPrefix = workspaceUrlPrefix();
		this.automatedGrouping = this.currentAccount.hasFeature('display_alert_intelligence');
		this.loadAutomatedGrouping.perform();
	}

	/**
	 * Loads the automated grouping settings and based on that it will either show the
	 * needs training screen or freddy insights screen.
	 */
	@(task(function* () {
		try {
			const response = yield fetch(`${this.fetch.host}${AMS_NAMESPACE}/${this.wsUrlPrefix}${AUTOMATED_GROUPING.FETCH_ALERT_INTELLIGENCE}`);
			const alertGrouping = response.ok ? yield response.json() : {};
			this.alertIntelligence = alertGrouping?.alert_intelligence;
			this.isNotEnabled = !this.alertIntelligence;
			if (this.alertIntelligence) {
				yield this.loadFreddyInsights.perform();
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) loadAutomatedGrouping;

	/**
	 * Loads the freddy insights and metrics is calculated and presented to the user.
	 */
	@(task(function* () {
		const insightsResponse = yield this.fetch.request(AUTOMATED_GROUPING.FETCH_ALERT_INTELLIGENCE_INSIGHTS).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		const freddyMetrics = insightsResponse.alert_grouping_metric;
		this.isFreddyInsightsAvailable = !!(freddyMetrics && Object.keys(freddyMetrics).length > 0)
		if (this.isFreddyInsightsAvailable) {
			const totAlertsReductionRatio = (freddyMetrics.total_alert_logs - freddyMetrics.total_alerts) / freddyMetrics.total_alert_logs
			const startDate = this.moment.moment(freddyMetrics.start_date).startOf('day');
			const endDate = this.moment.moment(freddyMetrics.end_date).startOf('day');
			const insightsDuration = endDate.diff(startDate, 'days');
			const lastRefreshed = TimeUtil.daysFromNow(endDate, this.moment);
			const related_alerts_percentage = `${Math.round(freddyMetrics.related_alerts_ratio * 100)}%`;
			const alerts_reduction_percentage = `${Math.round(totAlertsReductionRatio * 100)}%`;
			const incidents_avoided_percentage = `${Math.round(freddyMetrics.incidents_avoided_ratio * 100)}%`;
			this.freddyInsights = {
				...freddyMetrics,
				related_alerts_percentage, alerts_reduction_percentage, incidents_avoided_percentage,
				insightsDuration, lastRefreshed
			};
		}
	}).drop()) loadFreddyInsights;

	/**
	 * 
	 * @param {Boolean} showToast 
	 * It will either enable/disable the automated grouping functionality.
	 * If its disabled then we will show a confirmation pop up to validate the action.
	 */
	@action
	async toggleAlertCorrelation(showToast) {
		const value = this.alertIntelligence.enabled;
		const payload = {
			alert_intelligence: {
				enable: value
			}
		};
		try {
			await this.fetch.request(`${AMS_NAMESPACE}/${this.wsUrlPrefix}${AUTOMATED_GROUPING.TOGGLE_ALERT_INTELLIGENCE}`, {
				method: 'PUT',
				body: payload
			});
			this.disableAutomatedGroupingModal = false;
			if (showToast) {
				this.flashMessages.success(this.intl.t('fs.alert_intelligence.success_message'));
			}
		}
		catch (error) {
			set(this.alertIntelligence, 'enabled', !this.alertIntelligence.enabled);
			this.disableAutomatedGroupingModal = false;
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@action
	cancelDisablingAlertCorrelation() {
		set(this.alertIntelligence, 'enabled', true);
		this.disableAutomatedGroupingModal = false;
	}

	@action
	setAlertCorrelation() {
		if (this.alertIntelligence.enabled) {
			set(this.alertIntelligence, 'enabled', false);
			this.disableAutomatedGroupingModal = true;
		} else {
			set(this.alertIntelligence, 'enabled', true);
			this.toggleAlertCorrelation(true);
		}
	}

}