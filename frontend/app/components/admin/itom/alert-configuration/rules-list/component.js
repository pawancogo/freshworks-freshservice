import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { alias } from 'macro-decorators';
import { MODULE_URLS } from 'freshservice/utils/common';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { URLS, AMS_NAMESPACE, SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { APP_NAME, URLS as APP_URLS } from 'freshservice/constants/app-constants';
import { ALERT_RULES_PER_PAGE } from 'freshservice/constants/ams/alert-rule';
import { getIncidentsDisabledMsg } from 'freshservice/utils/ams-utils';

/*
  Desc: Displays set of Alert Configured Alert Rules
*/
export default class AdminItomRulesListComponent extends Component{
	wsUrlPrefix;
	linkToFormFields;

	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service('alerts') alertsService;

	@tracked page = 1;
	@tracked rules = null;
	@alias('meta.total_count') totalCount;

	appName		   = APP_NAME;
	perPageRecords = ALERT_RULES_PER_PAGE;
	adminHomeUrl   = MODULE_URLS.admin_home;
	learnMoreAlertAutomatorLink = SUPPORT_ARTICLE_LINKS.ALERT_AUTOMATOR;


	get isIncidentTypeDisabled() {
		return !this.currentAccount.isCurrentWsIncidentEnabled();
	}

	get showIncidentsInfoMsg() {
		return !(this.currentAccount.isCurrentWsIncidentEnabled() && this.currentAccount.isCurrentWsMajorIncidentEnabled());
	}

	get incidentsDisabledInfoMsg(){
		return getIncidentsDisabledMsg(this.intl, this.currentAccount,'fs.ams.workspace.alert_rules_banner_msgs.alert_rules');
	}

	get isMIMImpactOnAMSEnabled(){
		return this.currentAccount.hasFeature('major_incident');
	}

	get isRulesUpdateDisabled(){
		return this.alertsService.isWFAEnabled;
	}

	constructor() {
		super(...arguments);
		this.wsUrlPrefix = workspaceUrlPrefix();
		this.linkToFormFields = `/${this.wsUrlPrefix}${APP_URLS.FORM_FIELD_URL}`;
		this.loadAlertRulesTask.perform();
	}

	@(task(function* (params = {}) {

		let onError = (e) => {
			let status = e.errors[0].status;
			let errorText, timeout;

			if (status >= HTTP_STATUS_CODES.InternalServerError) {
				errorText = this.intl.t('fs.errors.service_unavailable');
				timeout = 20 * 1000;
			} else {
				errorText = this.intl.t('fs.errors.something_went_wrong');
				timeout = 5 * 1000;
			}

			this.error = true;
			run.next(() => {
				this.flashMessages.clearMessages();
				this.flashMessages.danger(errorText, { timeout });
			});
		};

		let alertRules = yield this.store
			.query('alertRule', { ...params })
			.catch(onError);

		if (alertRules) {
			this.error = false;
			this.meta = alertRules.meta;
			alertRules = alertRules.reject(rule => rule.isNew);
			this.rules = alertRules;
		}
	}).drop()) loadAlertRulesTask;

	updateElementPosition(event, element, classProperty) {

		let target = element.querySelector(classProperty);
		let { x, y } = element.getBoundingClientRect();

		if (event.dataTransfer.setDragImage) {
			event.dataTransfer.setDragImage(target, event.clientX - x, event.clientY - y);
		}
	}

	reorder(updatedList) {
		let reorderedList = {};

		updatedList.forEach((rule, index) => {
			let offset = this.page > 1 ? ((this.page - 1) * this.perPageRecords) : 0;
			reorderedList[rule.id] = offset + (index + 1);
		});

		// Silent save
		this.fetch.request(`${AMS_NAMESPACE}/${this.wsUrlPrefix}${URLS.ALERT_RULES_REORDER}`, {
			method: 'PUT',
			body: {
				'reorder_list': reorderedList,
				'per_page': this.perPageRecords,
				'page': this.page
			}
		});

		this.rules = updatedList;
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.loadAlertRulesTask.perform({ page, per_page: ALERT_RULES_PER_PAGE });
		run.later(() => window.scrollTo({top: 0, behavior: 'smooth'}), 100);
	}
    @action
	updateStatus(alert_rule, value) {
		alert_rule.active = value;
		alert_rule.save();
	}
    @action
	ruleItemDragStart({ event, element }) {
		if (event && element) {
			this.updateElementPosition(event, element, '.rule-item');
		}
	}
    @action
	ruleItemDragEnd({ sourceList, sourceIndex, targetList, targetIndex }) {
			if (sourceList === targetList && sourceIndex === targetIndex) {
				return;
			}

			const item = sourceList.objectAt(sourceIndex);

			sourceList.removeAt(sourceIndex)
			targetList.insertAt(targetIndex, item);

			this.reorder(targetList);
	}
}
