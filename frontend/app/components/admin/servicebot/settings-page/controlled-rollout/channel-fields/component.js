import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { TEAMS_LOADING_ERROR_CODE } from 'freshservice/constants/admin/servicebot/common';

export default class TestGroupsModal extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;

	@tracked teamsOptions = A([]);

	isTeams = this.args.appName === 'msteams';
	inputPlaceholder = 'freddy-ai-agent-testing';
	get isGchat() {
		return this.args.appName === 'gchat';
	}
	get channelNameLabel() {
		// Prefer GChat-specific label; fallback to generic "Channel name"
		return this.isGchat
			? this.intl.t('fs.gchat.controlled_rollout.channel.space_name')
			: this.intl.t('collab_widget.channel_name');
	}

	constructor() {
		super(...arguments);
		if(this.isTeams) {
			this.fetchMsTeamsGroupParents.perform();
		}
	}

	@(task(function *() {
		const results = yield this.fetch.request('collaboration/group-parents?tool=ms_teams').catch(error=>{
			console.error(error, 'unable to fetch msteams group parents');
			if (error.status === TEAMS_LOADING_ERROR_CODE) {
				this.flashMessages.danger(this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.teams_loading_msg'));
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		});

		this.teamsOptions = results?.data.items || [];
	})) fetchMsTeamsGroupParents;

	@action
	onTeamChange(newValue) {
		this.args.onTeamChange?.(newValue);
	}

	@action
	onChangeChannelName(event) {
		this.args.onChangeChannelName?.(event.target.value);
	}
}
