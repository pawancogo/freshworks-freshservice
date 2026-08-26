import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { MAX_VIEW_COUNT } from 'freshservice/constants/services/common';
import { URLS } from 'freshservice/constants/app-constants';

export default class AmsServicesPropertiesComponent extends Component {
	@service agentsGroups;
	@service store;
	@service intl;
	@service services;
	@service workspaces;
	@service currentAccount;
	@service('oncall-schedule') oncallScheduleService;

	@tracked onCallView = false;
	@tracked rosterTypeOncallMembers = null;
	@tracked assetType = null;

	get managedBy() {
		return this.agentsGroups.agents.find(
			(agent_id) => this.args.model.agentId == agent_id.id
		);
	}

	get managedByGroup() {
		return this.agentsGroups.groups.find(
			(group_id) => this.args.model.groupId == group_id.id
		);
	}

	get firstThreePrimaryMembers() {
		if (this.rosterTypeOncallMembers?.PRIMARY?.members) {
			return Object.values(this.rosterTypeOncallMembers.PRIMARY.members).slice(0, MAX_VIEW_COUNT);
		} else {
			return [];
		}
	}

	get isRosterMembersPresernt() {
		let isRosterPresent;
		isRosterPresent = this.rosterTypeOncallMembers === null || (Object.keys(this.rosterTypeOncallMembers?.PRIMARY?.members).length === 0 &&
				Object.keys(this.rosterTypeOncallMembers?.SECONDARY?.members).length === 0 && Object.keys(this.rosterTypeOncallMembers?.TERTIARY?.members).length === 0);
		return !isRosterPresent;
	}

	get canViewSchedule() {
		return this.oncallScheduleService.hasOncallFeature;
	}

	@task(function* () {
		if (this.args.model.groupId && this.canViewSchedule) {
			yield this.oncallScheduleService
				.getOncallNowRosterMembers(this.args.model.groupId)
				.then((data) => {
					this.rosterTypeOncallMembers = data;
				});
		}
	}) loadOncallNowMembers;

	@action
	didInsert() {
		this.loadOncallNowMembers.perform();
	}

	@action
	getUserUrl(id) {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {user: id});
	}

	@action
	toggleOncallViewMore() {
		this.onCallView = !this.onCallView;
	}
}
