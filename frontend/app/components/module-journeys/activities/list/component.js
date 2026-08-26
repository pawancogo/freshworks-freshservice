
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import Component from '@glimmer/component';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';
import { inject as service } from '@ember/service';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { getOwner } from '@ember/application';
export default class ActivitiesListComponent extends Component {
	@service intl;

	@tracked isComponentLoading = true;
	@tracked showActivityDetailsModal;
	@tracked activityIdForDetailsModal;
	@tracked journeyRequestIdForDetailsModal;
	@tracked messagePort;
	@tracked updatedActivityData;

	moduleService;

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:journey-request-activities`);
	}

	get tModulePluralCapitalized() {
		return this.intl.t(`fs.modules.${MODULE_CONFIG.modulePluralCapitalized}`);
	}

	get reactJourneyActivitiesComponentMap() {
		return REACT_COMPONENTS_MAP.journeys.journey_activities;
	}

	/**
	 * Callback for React component lifecycle events.
	 * Used to make the selector visible after mount.
	 */
	@action
	eventLifecycleCallback(message, messagePort) {
		if (message?.action === LIFECYCLE_EVENTS.componentMounted) {
			this.messagePort = messagePort;
			this.isComponentLoading = false;
			document.getElementById(
				this.reactJourneyActivitiesComponentMap.selectorId
			).style.display = 'block';
		}
	}

	@action
	messageCallback(message = {}) {
		const { payload: { activityData, type } } = message;
		if (type === 'journey-activity-title-click') {
			this.openActivityDetailsModal(activityData);
		} 
		// This is to update the activity details in the activity details modal via RTS
		if (type === 'rts-activity-update') {
			const { activityData } = message.payload;
			this.updatedActivityData = activityData;
		}
	}

	openActivityDetailsModal(activityData) {
		this.activityIdForDetailsModal = activityData.display_id;
		this.journeyRequestIdForDetailsModal = activityData.journey_request_id;
		this.showActivityDetailsModal = true;
	}

	@action
  closeActivityDetailsModal() {
    this.showActivityDetailsModal = false;
    this.activityIdForDetailsModal = null;
    this.journeyRequestIdForDetailsModal = null;
  }

	@action
	onModelParamsChange(modelParams) {
		if (this.messagePort) {
			this.messagePort.postMessage({
				action: 'updateModelParams',
				payload: { modelParams }
			});
		}
	}
}