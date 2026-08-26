/*
 * FIXME:
 *  - `source` to be moved as individual model instead of methods here
 */

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import {
	INTEGRATION_STATES,
	STEP_ROUTE_MAP
} from 'freshservice/constants/ams/integration';
import { jsonStringify } from 'freshservice/utils/common';
import { storageFor } from 'ember-local-storage';

import PcrStorageService from 'freshservice/services/pcr-storage';
import { MODULE_CONFIG } from 'freshservice/constants/alerts/module-config';
import Evented from '@ember/object/evented';
import { ITILDESK_AMS_NAMESPACE, URLS } from 'freshservice/constants/ams/common';

export default class AlertService extends PcrStorageService.extend(Evented) {

	legacyHasUnSavedFilter = false;
	hasEmberAlertEnabled = true;

	/**
	 * Table column headers preference key, getter/setter
	 */
	tableColumnWidthsPrefKey = `alertsListTableColumnWidths::${this.ACC_ID}::${this.USER_ID}`;

	@service fetch;
	@service currentUser;
	@service store;
	@service currentAccount;
	@service router;
	@service intl;
	@service flashMessages;

	@tracked sourcesList = A([]);
	@tracked alertsSourcesList = A([]);
	@tracked isViewLoading = false;

	@storageFor('module-view/table-customization') moduleViewCustomizedColumns;
	@storageFor('module-view/view-preference') moduleViewViewPreference;

	// For trial account
	get canAccessTrialAlertManagement(){
		let isAmsEnabled = this.currentAccount.hasWorkspaceFeature('alert_management');
		let isTrialAMS = this.currentAccount.hasFeature('display_alert_management');
		let canDoAdminTasks = (this.currentUser.hasAbility('admin_tasks')|| this.currentUser.hasAbility('configure_alert_management'));
		return isTrialAMS && !isAmsEnabled && canDoAdminTasks;
	}

	// Priv checks
	get canAccessAdminAlerts() {
		let isAmsEnabled = this.currentAccount.hasFeature('alert_management');
		let canManageAlerts = (this.currentUser.hasAbility('manage_alerts') || this.currentUser.hasAbility('configure_alert_management'));

		return isAmsEnabled && canManageAlerts;
	}

	get canManageAlerts() {
		return (
			this.currentAccount.hasFeature('alert_management') &&
			this.currentUser.hasAbility('manage_alerts')
		);
	}

	get canViewAlerts() {
		return (
			this.currentAccount.hasFeature('alert_management') &&
			this.currentUser.hasAbility('view_alerts')
		);
	}

	get isAMSEnabled() {
		return this.currentAccount.hasFeature('alert_management');
	}

	get canConfigureAMS() {
		return this.currentUser.hasAbility('configure_alert_management')
	}

	get hasOnlyDisplayAlertManagement() {
		return this.currentAccount.hasFeature('display_alert_management') && !this.currentAccount.hasFeature('alert_management');
	}

	get isMIMImpactsEnabled() {
		return this.currentAccount.hasFeature('major_incident');
	}

	get isWFAEnabled() {
		return this.currentAccount.hasTempFeature('alert_rules_migration')
	}

	constructor() {
		super(...arguments);
		super.setModuleConfig(MODULE_CONFIG);
	}

	getStorageCustomizedColumns() {
		return this.moduleViewCustomizedColumns.get(`${MODULE_CONFIG.module}::${this.currentAccount.id}::${this.currentUser.userId}`)
	}

	getStorageViewPreference() {
		return this.moduleViewViewPreference.get(`${MODULE_CONFIG.module}::${this.currentAccount.id}::${this.currentUser.userId}`)
	}

	/**
	 * Checks if an alertsList is archived list or not.
	 *
	 * @param - empty
	 * @returns {boolean} Returns true if queryParams.view
	 * property of the router.currentRoute object equals 'archived'; otherwise, returns false.
	 *
	 * @example
	 * const isArchived = alertService.isArchivedAlertsList;
	 * console.log(isArchived); // true or false
	 */

		get isArchivedAlertsList() {
			return this.router.currentRoute?.queryParams.view === 'archived';
		}

	/**
	 * Common transition handler for steps
	 *   - configuration(1 in edit mode), field-mapping(2), severity-mapping(3)
	 *
	 * @public
	 * @method handleTransition
	 * @param transition: Object
	 */
	handleTransition(transition) {

		let integration = this.context.integration;
		let isDraft = integration.state === INTEGRATION_STATES.DRAFT;
		let isDirty = integration.hasDirtyAttributes;
		let isDeleted = integration.isDeleted;
		let draftStateMsg = this.intl.t(
			'fs.ams.admin.integration.status_texts.draft_state_success'
		);

		// Is transition happening within any of the four steps?, then no draft toastr.
		let isTargetWithInSteps =
			Object.values(STEP_ROUTE_MAP).indexOf(transition.to.localName) > -1;

		// Show draft state warning toastr when moving out with pending changes in draft mode
		let showDraftToastr = () => {
			if (!isTargetWithInSteps && isDraft) {
				this.flashMessages.info(draftStateMsg);
			}
		};

		if(isDeleted){
			//If delete action is done and transition to Integration list page. Then dont need to check dirty attributes on this transition.
			return;
		}
		if (isDirty) {
			let hasUserCancelled = !confirm(
				this.intl.t('fs.ams.admin.integration.unsaved_changes_warning')
			);
			if (hasUserCancelled) {
				transition.abort();
			} else {
				integration.rollbackAttributes();
				showDraftToastr();
			}
		} else {
			showDraftToastr();
		}
	}

	canConfigureAms(workspaceId) {
		//TODO: 'manage_alert' check needs to be removed once ESM migrations are done for all accounts
		return this.currentUser.hasAbility('configure_alert_management', workspaceId);
	}

	/**
	 * Below code will fetch the human display Id for the incident associated to the alert using
	 * the incident ID of the alerts array by making a request to an API endpoint
	 * and updating the "incidentDisplayId" property of each alert object if it doesn't have one.
	 *
	 * we should only fetch the human display Id(incidentDisplayId) if the alert has an incidentId and also
	 * it shouldn't have an incidentDisplayId . This is done to reduce the traffic and loading time
	 */
	@(task(function* (alerts) {
		let incidentIds = [];

		alerts.forEach(alert => {
			const id = +alert.get("incidentId");
			if (id > 0 && !alert.get("incidentDisplayId")) {
				incidentIds.push(id);
			}
		});

		if (incidentIds.length > 0) {
			const queryParams = new URLSearchParams({ ids: jsonStringify(incidentIds) });
			const URL = `${ITILDESK_AMS_NAMESPACE}/tickets?${queryParams}`;
			const alertDisplayIds = yield this.fetch.request(URL).catch(() => {
				return { tickets: [] };
			})
			alerts.forEach(alert => {
				const alertIncidentId = alert.get('incidentId');
				const incidentDisplayId = alertDisplayIds.tickets.find(ticket => ticket.id === alertIncidentId)?.human_display_id;
				if (incidentDisplayId) {
					alert.set('incidentDisplayId', incidentDisplayId);
				}
			});
		}
	}).drop()) mapIncidentToAlerts;

	@task(function* (alerts, incidentId, incidentRefId) {
		let params = {
			alerts: {
				ids: alerts.mapBy('id').map(id => parseInt(id)),
				incident_id: incidentId,
				incident_ref_id: incidentRefId,
			},
			update_field: 'incident_id',
		};
		const response = yield this.fetch
			.request(URLS.ALERT_BULK_ACTION, {
				method: 'PUT',
				body: params,
			})
			.catch(() => { throw new Error(this.intl.t('fs.errors.something_went_wrong')); });
		
		let successfulAlerts = alerts;
		let failedAlerts = A([]);

		if (response?.failed_alert_ids?.length > 0) {
			successfulAlerts = alerts.filter(alert => !response.failed_alert_ids.includes(parseInt(alert.id)));
			failedAlerts = alerts.filter(alert => response.failed_alert_ids.includes(parseInt(alert.id)));
		}
		
		return {
			success: successfulAlerts,
			failed: failedAlerts
		};
	}).drop() doBulkAssociateIncident;
}
