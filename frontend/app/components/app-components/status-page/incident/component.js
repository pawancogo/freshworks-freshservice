import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import moment from 'moment';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { SERVICE_INCIDENT_STATUS } from 'freshservice/constants/admin/status-page/common';

export default class AppComponentsStatusPageIncidentComponent extends Component {
	@reads('args.source') source;
	@reads('args.additionalInfo.statusPages') statusPages;

	@service currentUser;
	@service store;
	@service intl;
	@service moment;

	@tracked statusIncident = null;
	@tracked statusIncidents = null;
	@tracked statusUpdate = null;
	@tracked isIncidentFormOpened = false;
	@tracked isUpdateFormOpened = false;
	@tracked editedIncident = null;
	@tracked isIncidentDetailsShown = false;
	@tracked reloadData = false;
	@tracked showModalHeaderBackBtnLink = false;
	@tracked selectedStatusPage = null;
	@tracked isDisruptionListOpen = false;
	@tracked isStatusPagesOpen = false;
	@tracked disruptionListMode = 'details';

	constructor() {
		super(...arguments);
		// Assert mandatory params
		assert(
			'ticket model is required to create the status-incident',
			isPresent(this.source)
		);
		this.source.statusPageRefId && this.loadStatusIncidents.perform();
	}

	// This is used to check if the user can create and edit the status page incidents.
	get hasUpsertPermission() {
		return this.currentUser.hasAbility(
			'manage_status_page_incidents',
			this.source.workspaceId
		);
	}

	// Checks if the user can delete status page incidents.
	get hasDeletePermission() {
		return this.currentUser.hasScopedAbilities(
			["delete_status_page_incidents"],
			this.source
		);
	}

	get statusPage() {
		if (
			!this.statusPages ||
			this.statusPages.length === 0 ||
			!this.statusIncident
		) {
			return null;
		}

		const targetId = String(this.statusIncident.statusPageId);

		return this.statusPages.findBy('id', targetId);
	}

	getIncidentsDateInfo(incident) {
		const displayText =
			incident.createdAt === incident.updatedAt ? 'published_on' : 'updated_on';
		const displayTime = TimeUtil.formatDate(
			incident.updatedAt,
			'MMM D, YYYY [at] h:mm A',
			this.moment
		);
		return `${this.intl.t(`fs.common.${displayText}`)} ${displayTime}`;
	}

	get disruptions() {
		if (!this.statusIncidents || !this.statusIncidents.length) {
			return [];
		}

		return (this.statusIncidents || []).map((statusIncident) => {
			return {
				item: statusIncident,
				humanDisplayId: statusIncident.humanDisplayId,
				title: statusIncident.statusPage?.get('name') || '',
				name: statusIncident.title,
				dateInfo: this.getIncidentsDateInfo(statusIncident),
				statusDetails: statusIncident.statusDetails,
			};
		});
	}

	get widgetConfig() {
		return {
			publishBtnText: this.intl.t(
				'fs.status_page.tickets.widget.publish_incident'
			),
			publishBtnTooltipText: this.intl.t(
				'fs.status_page.tickets.widget.publish_incident_limit_reached_tooltip_text'
			),
			isLimitReached: this.isLimitReached,
			hasUpsertPermission: this.hasUpsertPermission,
			hasDisruptionsToUpdate: this.disruptionsNotResolved?.length > 0,
			emptyStateMessage: this.intl.t('fs.status_page.tickets.widget.no_published_status_page'),
		};
	}

	get disruptionsNotResolved() {
		return this.statusIncidents?.rejectBy(
			"status",
			SERVICE_INCIDENT_STATUS.RESOLVED
		);
	}

	get isLimitReached() {
		return this.statusIncidents?.length >= this.statusPages?.length;
	}

	get statusPagesWithoutIncidents() {
		if (!this.statusIncidents || !this.statusIncidents.length) {
			return this.statusPages;
		} else {
			return this.statusPages.filter(
				(statusPage) =>
					this.statusIncidents.filterBy('statusPageId', String(statusPage.id)).length === 0
			);
		}
	}

	getSortedIncidents(incidents) {
		return incidents.toArray().sort((a, b) => {
			const aOngoing = a.status === 1;
			const bOngoing = b.status === 1;

			// Rule 1: ongoing first
			if (aOngoing !== bOngoing) {
				return aOngoing ? -1 : 1;
			}
			// Rule 2: newest created_at first
			return new Date(b.created_at) - new Date(a.created_at);
		});
	}

	@action
	showIncidentDetails(selectedIncident) {
		this.statusIncident = selectedIncident;
		this.isIncidentDetailsShown = true;
	}

	@action
	closeIncidentDetails() {
		this.isIncidentDetailsShown = false;
	}

	@action
	onDeleteSuccess() {
		this.loadStatusIncidents.perform().then(() => {
			if (this.statusIncidents?.length === 0) {
				this.closeDisruptionsList();
			}
		});
		this.statusIncident = null;
		this.store.unloadAll('status-update');
		this.source.reload();
		this.isIncidentDetailsShown = false;
	}

	/**
	 * Fetching status-incident record
	 */
	@(task(function* () {
		const statusIncidents = yield this.store.query('status-incident', {
			adapterOptions: {
				channel_id: this.source.id,
			},
		});
		this.statusIncidents = this.getSortedIncidents(statusIncidents);
	}).drop())
	loadStatusIncidents;

	setEditedIncident(statusPageId) {
		const statusPage = this.store.peekRecord('status-page', String(statusPageId));
		if (this.statusIncident?.statusPageId !== statusPageId) {
			this.editedIncident = this.store.createRecord('status-incident', {
				startedAt: moment().startOf('minute').toDate(),
				statusPage: statusPage
			});
		} else {
			this.editedIncident = this.statusIncident;
		}
	}

	setStatusUpdate() {
		this.statusUpdate = this.store.createRecord('status-update', {
			postedOn: moment().startOf('minute').toDate(),
			incident: this.statusIncident,
		});
	}

	@action
	showIncidentForm(statusPage) {
		this.selectedStatusPage = statusPage;
		this.setEditedIncident(Number(statusPage.id));
		this.isIncidentFormOpened = true;
	}

	@action
	onSave() {
		this.loadStatusIncidents.perform().then(() => {
			if (this.statusPagesWithoutIncidents.length === 0) {
				this.closeStatusPagesModal();
			}
			this.source.reload();
		});
	}

	@action
	hideIncidentForm() {
		this.editedIncident = null;
		this.isIncidentFormOpened = false;
		this.selectedStatusPage = null;
	}

	@action
	showUpdateForm(showModalHeaderBackBtnLink) {
		this.setStatusUpdate();
		this.isUpdateFormOpened = true;
		this.showModalHeaderBackBtnLink = showModalHeaderBackBtnLink;
	}

	/**
	 * Opens the disruption list modal to show details.
	 * Clicking a disruption opens the details view.
	 */
	@action
	showDisruptionsListForDetails() {
		this.disruptionListMode = 'details';
		this.isDisruptionListOpen = true;
	}

	/**
	 * Opens the disruption list modal for posting updates.
	 * Clicking a disruption opens the update form without back button.
	 */
	@action
	showDisruptionsListForUpdate() {
		this.disruptionListMode = 'update';
		this.isDisruptionListOpen = true;
	}

	/**
	 * Handles disruption selection based on current mode.
	 * - 'details': Opens incident details view
	 * - 'update': Opens update form without back button
	 */
	@action
	onDisruptionSelect(selectedIncident) {
		this.statusIncident = selectedIncident;
		if (this.disruptionListMode === 'details') {
			this.showIncidentDetails(selectedIncident);
		} else {
			this.showUpdateForm(false);
		}
	}

	/**
	 * Closes the disruption list modal.
	 */
	@action
	closeDisruptionsList() {
		this.isDisruptionListOpen = false;
	}

	/**
	 * Opens the status page list modal for publishing new incidents.
	 * Closes the disruption list modal first if it was open.
	 */
	@action
	showStatusPagesList() {
		this.isStatusPagesOpen = true;
	}

	/**
	 * Closes the status page list modal.
	 */
	@action
	closeStatusPagesModal() {
		this.isStatusPagesOpen = false;
	}

	/**
	 * If back link is clicked, it will keep incident details modal open
	 * else, if cancel btn is clicked, it will close both form and incident details
	 * @param {*} shouldCloseIncidentDetails
	 */
	@action
	hideUpdateForm(shouldCloseIncidentDetails) {
		this.isUpdateFormOpened = false;
		if (!shouldCloseIncidentDetails) {
			this.isIncidentDetailsShown = true;
		} else if (this.statusUpdate.isNew || this.statusUpdate.isDeleted) {
			this.isIncidentDetailsShown = false;
		}
	}

	@action
	setReloadData(isReload) {
		this.reloadData = isReload;
	}
}
