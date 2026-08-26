import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { JOURNEY_ENTITY_STATUS_MAP as STATUS_MAP } from 'freshservice/constants/module-journeys';

const EDITABLE_STATUSES = [STATUS_MAP.in_progress, STATUS_MAP.cancelled, STATUS_MAP.completed, STATUS_MAP.failed, STATUS_MAP.expired];

export default class JourneyOwnerWidgetComponent extends Component {
  @service intl;
  @service fetch;
  @service('agents-groups') agentsGroups;
	@service currentUser;
  @service flashMessages;
	@service exceptionHandler;
	@service('journey-request') journeyRequestService;
	@service workspaces;
  @tracked journeyRequest;

  constructor() {
    super(...arguments);
		this.journeyRequest = this.args.journeyRequest;
  }

	get workspaceId() {
		return this.journeyRequest.workspaceId; 
	}

	get workspace() {
		return this.workspaces.getWorkspaceObjectById(this.workspaceId);
	}

	get restrictBusinessAgents() {
		return this.workspace.isBizAgentsRestricted;
	}

	get isRequestInEligibleState() {
		return this.journeyRequest && EDITABLE_STATUSES.includes(this.journeyRequest.status);
	}

  get hasEditJourneyRequestPrivilege() {
    return this.journeyRequestService.canEditRequest;
  }

  get disableAgentGroups() {
		return !this.hasEditJourneyRequestPrivilege || !this.isRequestInEligibleState;
  }

  @action
	onGroupChange(group){
		set(this.journeyRequest, "groupId", group && group.id);
	}

	@action 
	onAgentChange(agent){
		set(this.journeyRequest,"ownerId", agent && agent.id);
	}

  /**
   * This method is to update the owner of the journey request
   */
  @(task(function* () {
		try {
			yield this.fetch.request(`journeys/requests/${this.journeyRequest.displayId}`, {
				method: 'PATCH',
				body: {
					owner_id: +this.journeyRequest?.ownerId || null,
	        group_id: +this.journeyRequest?.groupId || null
				}
			}, null, 'journey');
			this.flashMessages.success(this.intl.t('fs.journeys.journey_requests.owner_updated'));
			this.args.refreshJourneyRequest.perform(); // Refresh the journey request details after updating the owner to handle RBAC post update
		} catch (err) {
			this.exceptionHandler.handleException(err);
		}

	}).drop()) updateJourneyOwner;
}