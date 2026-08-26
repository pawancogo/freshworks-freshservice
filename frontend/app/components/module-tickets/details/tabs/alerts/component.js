import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action, get } from '@ember/object';
import { capitalize, camelize } from '@ember/string';
import { A, isArray } from '@ember/array';
import { alias } from 'macro-decorators';
import { ALERT_SOURCE_ID } from 'freshservice/constants/ticket';

const DEBOUNCE_DELAY = 500;
export default class ModuleTicketsDetailsTabsAlertsComponent extends Component {
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;
	@service store;
	@service modal;
	@service('services') servicesService;
	@service('alerts') alertsService;

	/**
	 * TODO: During flag cleanup of itom_dis_alert_inc, move this showAssociateIncidentModal to
	 * ModuleTickets::Details::Tabs::Alerts::AssociateIncident component.
	 */
	@alias('modal.showAssociationModal') showAssociateIncidentModal;

	@tracked associatedAlertsList = A([]);
	@tracked associatedArchivedAlertsList = A([]);
	@tracked showAlertDetachConfirmModal = false;
	@tracked selectedAlerts = A([]);
	@tracked services = [];

	alertTypes = ['alerts', 'archived_alerts']

	get ticketModel() {
		return this.args.model;
	}

	get hasAlertIntelligenceFeature() {
		return this.currentAccount.hasFeature('display_alert_intelligence');
	}

	get isDetachAlertFeatureEnabled() {
		return this.currentAccount.hasTempFeature('itom_dis_alert_inc');
	}

	get defaultQueryParam() {
		return { entity_id: this.args.model.id, module_name: 'tickets' }
	}

	capitalizeAndCamelize(alertType) {
		return capitalize(camelize(alertType));
	}

	@task(function* () {
		yield this.store.query('alert', this.defaultQueryParam)
			.then((response) => {
				this.associatedAlertsList = response;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
	}).drop() fetchAlertsList;


	@task(function* () {
		const queryParamsForArchivedList = { ...this.defaultQueryParam, view: 'archived' };
		yield this.store.query('alert', queryParamsForArchivedList)
			.then((response) => {
				this.associatedArchivedAlertsList = response;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
	}).drop() fetchArchivedAlertsList;

	constructor() {
		super(...arguments);
		this.fetchAlertsList.perform();
		this.fetchArchivedAlertsList.perform();
		this.showAssociateIncidentModal = false;
	}

	@action
	getAlertsListBasedOnType(alertType) {
		return get(this, `associated${this.capitalizeAndCamelize(alertType)}List`);
	}

	@action
	getAlertsTaskBasedOnType(alertType) {
		return get(this, `fetch${this.capitalizeAndCamelize(alertType)}List`);
	}

	@action
	hideHeader(alertType) {
		if (alertType === 'archived_alerts') {
			return this.getAlertsListBasedOnType(alertType).length || this.getAlertsTaskBasedOnType(alertType).isRunning;
		} else {
			return true;
		}
	}

	/**
	 * Show alert section if the source of incident is Alert (even if there are no alerts)
	 * For other sources, show alert section if there are any alerts for the given alert type.
	 *
	 * @param {string} alertType - The type of alert to check.
	 * @returns {boolean} - True if the alert section should be shown, false otherwise.
	 */
	@action
	shouldShowAlertSection(alertType) {
		return this.ticketModel.currentSource === ALERT_SOURCE_ID || this.getAlertsListBasedOnType(alertType).length > 0;
	}

	@action
	canManageAlerts(alert = null) {
		if (this.isDetachAlertFeatureEnabled) {
			const isEligibleToDetach = this.currentUser.hasAbility('manage_alerts', this.ticketModel.workspaceId);
			return alert ? (!this.ticketModel.archived && !alert.archived && isEligibleToDetach) : !this.ticketModel.archived && isEligibleToDetach;
		}
		if (alert) {
			return this.showFreddyIcon(alert) && !this.ticketModel.archived && !alert.archived;
		}
		return false;
	}


	@action
	showFreddyIcon(alert) {
		return this.hasAlertIntelligenceFeature && (alert.incidentAttachedBy === 'freddy')
	}

	@action
	detachAlertConfirmation(alerts) {
		this.selectedAlerts = isArray(alerts) ? alerts : A([alerts]);
		this.showAlertDetachConfirmModal = true;
	}

	@action
	showAssociateIncident() {
		this.showAlertDetachConfirmModal = false;
		this.showAssociateIncidentModal = true;
	}

	@action
	onSelectAlerts(selectedAlerts) {
		this.selectedAlerts = selectedAlerts;
	}

	get detachConfirmationMessage() {
		if (this.selectedAlerts.length > 1) {
			return {
				title: this.intl.t('fs.tickets.alerts.detach_alert_title_multiple', { num: this.selectedAlerts.length }),
				description: this.intl.t('fs.tickets.alerts.detach_alert_msg_multiple', { num: this.selectedAlerts.length }),
				warning: this.intl.t('fs.tickets.alerts.detach_alert_note_multiple')
			}
		}
		const selectedAlert = this.selectedAlerts.firstObject;
		return {
			title: this.intl.t('fs.tickets.alerts.detach_alert_title'),
			description: this.intl.t('fs.tickets.alerts.detach_alert_msg', { alertId: selectedAlert.displayId }),
			warning: this.intl.t('fs.tickets.alerts.detach_alert_note')
		}
	}

	@action
	detachAlert() {
		if (this.selectedAlerts?.length > 1) {
			this.alertsService.doBulkAssociateIncident.perform(this.selectedAlerts, null, null)
				.then((response) => {
					this.showAlertDetachConfirmModal = false;
					this.selectedAlerts = response.success;
					this.onAfterAlertDetachAttach();
					if (response.failed.length === 0) {
						this.flashMessages.success(this.intl.t('fs.tickets.alerts.detach_success'));
					} else {
						this.flashMessages.danger(this.intl.t('fs.ams.bulk_actions.failure.disassociate_cnt_alert', { alert_count: response.failed.length }) );
					}
					this.selectedAlerts = A([]);
				}).catch(() => {
					this.showAlertDetachConfirmModal = false;
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		} else {
			let params = {
				alerts: {
					incident_id: parseInt(this.ticketModel.id),
					incident_ref_id: this.ticketModel.stats.ticket_id,
					incident_workspace_id: this.ticketModel.workspaceId
				}
			};
			const selectedAlert = this.selectedAlerts.firstObject;
			selectedAlert.detachAlertFromIncident(params)
				.then(() => {
					this.showAlertDetachConfirmModal = false;
					this.onAfterAlertDetachAttach();
					this.flashMessages.success(this.intl.t('fs.tickets.alerts.detach_success'));
					this.selectedAlerts = A([]);
				})
				.catch(() => {
					this.showAlertDetachConfirmModal = false;
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		}
	}

	@action
	async associateIncidentCB(successAlerts = this.selectedAlerts) {
		this.showAssociateIncidentModal = false;
		this.onAfterAlertDetachAttach(successAlerts);
		this.selectedAlerts = A([]);
	}

	async onAfterAlertDetachAttach(selectedAlerts = this.selectedAlerts) {
		selectedAlerts.forEach(async (alert) => {
			document.querySelector(`#associated-alert-${alert.id}`).classList.add('transform-delete');
			await timeout(DEBOUNCE_DELAY);
			alert.unloadRecord();
		});
	}
}
