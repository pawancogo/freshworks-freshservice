import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

const rootKey = 'fs.journeys.journey_requests.auto_refresh';
export default class ModuleJourneysRequestDetailsAutoRefreshComponent extends Component {
	@service intl;
	@service("sockets.journey-request-details-rts") journeyRequestDetailsRts;
	@service fetch;
	@service store;
	@service logger;
	get showAutoRefreshNotification() {
		return this.journeyRequestDetailsRts.isPillVisible && (this.recentRequestUpdate?.isDifferentActor || this.phaseUpdates?.length > 0 || this.activityUpdates?.length > 0);
	}

	/**
	 * Returns the updates that are triggered by different actors
	 */
	get recentRequestUpdate() {
		return this.journeyRequestDetailsRts.requestStatusUpdates[this.journeyRequestDetailsRts.requestStatusUpdates.length - 1];
	}

	get phaseUpdates() {
		return this.journeyRequestDetailsRts.phaseUpdates.filter(update => update.isDifferentActor);
	}

	get activityUpdates() {
		return this.journeyRequestDetailsRts.activityUpdates.filter(update => update.isDifferentActor);
	}

	get notificationInfoText() {
		let requestCount = 0, phaseCount = 0,	activityCount = 0

		// if the recent request update is by different actor, then show the notification
		if (this.recentRequestUpdate?.isDifferentActor) {
			requestCount = 1;	
		}
		phaseCount = this.phaseUpdates?.length;
		activityCount = this.activityUpdates?.length;

		const andText = this.intl.t('fs.common.and'); // "and"
		const comma = ', ';
		const parts = [];

		if (requestCount) {
			parts.push(this.intl.t(`${rootKey}.request_update`, { count: 1 }));
		}
		if (phaseCount) {
			parts.push(this.intl.t(`${rootKey}.phase_update`, { count: phaseCount }));
		}
		if (activityCount) {
			parts.push(this.intl.t(`${rootKey}.activity_update`, { count: activityCount }));
		}

		let label = '';
		if (parts.length === 1) {
			label = `${parts[0]}`;
		} else if (parts.length === 2) {
			label = `${parts[0]} ${andText} ${parts[1]}`;
		} else if (parts.length === 3) {
			label = `${parts[0]}${comma}${parts[1]} ${andText} ${parts[2]}`;
		}
		// Updated text is added in the template
		return label;
	}

	get phaseUpdatesLabel() {
		return (this.phaseUpdates.length > 0) ?
				this.intl.t(`${rootKey}.phase_update`, { count: this.phaseUpdates?.length }) : "";
	}

	get activityUpdatesLabel() {
		return (this.activityUpdates.length > 0) ?
				this.intl.t(`${rootKey}.activity_update`, { count: this.activityUpdates?.length }) : "";
	}

	get onlyActivityUpdatesPresent() {
		return this.activityUpdates.length > 0 && !this.recentRequestUpdate && !this.phaseUpdates.length
	}

	get onlyPhaseUpdatesPresent() {
		return this.phaseUpdates.length > 0 && !this.recentRequestUpdate && !this.activityUpdates.length
	}



	@action
	hideNotification() {
		this.journeyRequestDetailsRts.hideNotification();
	}

	@action
	onAutoRefreshReload() {
		// When we have only activity updates (by different actors) and no request or phase updates, 
		// then we need to reload the activities
		if (this.onlyActivityUpdatesPresent) {
			this.journeyRequestDetailsRts.reloadSpecificActivities = true;
			this.journeyRequestDetailsRts.hideNotification();
		} else if (this.onlyPhaseUpdatesPresent) {
			this.journeyRequestDetailsRts.setEntityReloadState(true, false); // Reload only the phase list
			this.journeyRequestDetailsRts.resetUpdates();
		} else {
			this.args?.onAutoRefreshReload();
			this.journeyRequestDetailsRts.resetUpdates();
		}
	}
}
