import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import {action, set} from '@ember/object';
import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { SUPPORT_ARTICLE_LINKS, AMS_NAMESPACE } from 'freshservice/constants/ams/common';
import { URLS } from 'freshservice/constants/app-constants';
import { ALERT_AUTOMATION_SETTINGS, AUTOMATED_GROUPING, FREDDY_INSIGHTS_DEMO } from 'freshservice/constants/ams/alert-rule';
import TimeUtil from "freshservice/utils/time-util";

export default class AutomationSettingsComponent extends Component {
  wsUrlPrefix = null;
	linkToFormFields = null;
  freddyInsightsURLs = FREDDY_INSIGHTS_DEMO;
	learnMoreAlertAutomatorLink = SUPPORT_ARTICLE_LINKS.ALERT_AUTOMATOR;

  @service intl;
  @service fetch;
  @service currentAccount;
  @service flashMessages;
  @service moment;
  @service('alerts') alertsService;

  @tracked isSettingsLoaded =  false;
  @tracked isGroupingLoaded =  false;
  @tracked reopenToggle = false;
  @tracked changePriority = false;
  @tracked resolveIncident = false;
  @tracked alertIntelligence;
  @tracked disableAutomatedGroupingModal = false;
  @tracked isFreddyInsightsAvailable = false;
  @tracked freddyInsights =  {};

  get isIncidentTypeDisabled() {
		return !this.currentAccount.isCurrentWsIncidentEnabled();
	}

  get isMiTypeDisabled(){
    return this.currentAccount.isCurrentWsMajorIncidentEnabled();
  }

	get isSettingsUpdateDisabled(){
		return this.alertsService.isWFAEnabled;
	}

	get restrictSettingsModification(){
		return this.isSettingsUpdateDisabled || this.isIncidentTypeDisabled;
	}

  constructor() {
    super(...arguments);
    this.wsUrlPrefix = workspaceUrlPrefix();
		this.linkToFormFields = `/${this.wsUrlPrefix}${URLS.FORM_FIELD_URL}`;
    if(!this.isIncidentTypeDisabled) {
      this.support = { ...SUPPORT_ARTICLE_LINKS };
      this.automatedGrouping = this.currentAccount.hasFeature('display_alert_intelligence');
      this.loadAutomatedGrouping();
      this.loadAutomationSettings();
    }
  }


  loadFreddyInsights() {
    this.fetch.request(AUTOMATED_GROUPING.FETCH_ALERT_INTELLIGENCE_INSIGHTS)
      .then((insightsResponse) => {
        const freddyMetrics = insightsResponse.alert_grouping_metric;
        this.isFreddyInsightsAvailable = !!(freddyMetrics && Object.keys(freddyMetrics).length > 0)
        if (this.isFreddyInsightsAvailable){
          const totAlertsReductionRatio = (freddyMetrics.total_alert_logs - freddyMetrics.total_alerts)/freddyMetrics.total_alert_logs
          const startDate = this.moment.moment(freddyMetrics.start_date).startOf('day');
          const endDate = this.moment.moment(freddyMetrics.end_date).startOf('day');
          const insightsDuration = endDate.diff(startDate, 'days');
          const lastRefreshed = TimeUtil.daysFromNow(endDate,this.moment);
          const related_alerts_percentage =`${Math.round(freddyMetrics.related_alerts_ratio * 100)}%`;
          const alerts_reduction_percentage =`${Math.round(totAlertsReductionRatio * 100)}%`;
          const incidents_avoided_percentage =`${Math.round(freddyMetrics.incidents_avoided_ratio * 100)}%`;
          this.freddyInsights = {
            ...freddyMetrics,
            related_alerts_percentage, alerts_reduction_percentage, incidents_avoided_percentage,
            insightsDuration, lastRefreshed
          };
        }
      }).catch(() => {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      });
  }

  //TODO: Refactor this fetch code to use ember fetch for fetching automated grouping api.
  loadAutomatedGrouping() {
    fetch(`${this.fetch.host}${AMS_NAMESPACE}/${this.wsUrlPrefix}${AUTOMATED_GROUPING.FETCH_ALERT_INTELLIGENCE}`).then((response) => {
			if (response.status === 500)
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			else
				return (response.ok ? response.json() : {});
		}).then(alertGrouping => {
      this.alertIntelligence = alertGrouping?.alert_intelligence;
      this.isNotEnabled = !this.alertIntelligence;
      this.isGroupingLoaded = true;
      if(this.alertIntelligence) this.loadFreddyInsights();
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
	}

  loadAutomationSettings() {
    this.fetch.request(`${AMS_NAMESPACE}/${this.wsUrlPrefix}${ALERT_AUTOMATION_SETTINGS.FETCH_AUTOMATION_SETTINGS}`).then(automationSettings => {
      this.reopenToggle = automationSettings?.automation_settings.incident_reopen;
      this.changePriority = automationSettings?.automation_settings.escalate_priority;
      this.resolveIncident = automationSettings?.automation_settings.incident_resolve;
      this.isSettingsLoaded = true;
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }

  updateAlertConfiguration(state, settingName) {
    const payload = {
      "automation_settings": {
        "incident_reopen": this.reopenToggle,
        "escalate_priority": this.changePriority,
        "incident_resolve": this.resolveIncident
      }
    };
    this.fetch.request(`${AMS_NAMESPACE}/${this.wsUrlPrefix}${ALERT_AUTOMATION_SETTINGS.TOGGLE_AUTOMATION_SETTINGS}`, {
      method: 'PUT',
      body: payload
    }).then(() => {
      this.flashMessages['success'](this.intl.t(`fs.automation_settings.msg.${settingName}.${state}`));
    }).catch(() => {
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }

  @action
  toggleReopenIncident(value) {
    this.reopenToggle = value;
    this.updateAlertConfiguration(value ? 'enabled': 'disabled', 'incident_reopen');
  }

  @action
  toggleChangePriority(value) {
    this.changePriority = value;
    this.updateAlertConfiguration(value ? 'enabled': 'disabled', 'escalate_priority');
  }

  @action
  toggleResolveIncident(value) {
    this.resolveIncident = value;
    this.updateAlertConfiguration(value ? 'enabled': 'disabled', 'incident_resolve');
  }

  @action
  toggleAlertCorrelation(showToast) {
    const value = this.alertIntelligence.enabled;
    const payload = {
      alert_intelligence: {
        enable: value
      }
    };
    this.fetch.request(`${AMS_NAMESPACE}/${this.wsUrlPrefix}${AUTOMATED_GROUPING.TOGGLE_ALERT_INTELLIGENCE}`, {
      method: 'PUT',
      body: payload
    }).then(() => {
      this.disableAutomatedGroupingModal = false;
      if(showToast) {
        this.flashMessages.success(this.intl.t('fs.alert_intelligence.success_message'));
      }
    }).catch(() => {
      set(this.alertIntelligence, 'enabled', !this.alertIntelligence.enabled);
      this.disableAutomatedGroupingModal = false;
      this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    });
  }

  @action
  cancelToggleAlertCorrelation() {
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
