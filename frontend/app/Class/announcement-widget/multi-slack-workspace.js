import { getOwner } from '@ember/application';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { SLACK_GROUPS_ENDPOINT, SLACK_WS_ENDPOINT } from 'freshservice/constants/dashboard/announcement-widget'

export default class MultiSlackWorkspace {
	constructor(context, params) {
		this.owner = getOwner(context);
		this.fetch = this.owner.lookup('service:fetch');
		this.currentUser = this.owner.lookup('service:currentUser');
		this.currentAccount = this.owner.lookup('service:currentAccount');
		this.updateSlackWorkspacesSchema = params.updateSlackWorkspacesSchema;
		this.updateModelSlackChannelIds = params.updateModelSlackChannelIds;
		this.updateSlackGroupsSchema = params.updateSlackGroupsSchema;
		this.params = params;
	}

	get model(){
		return this.params.model;
	}

	get isEditAnnouncement(){
		return !this.model.isNew;
	}

	get multiWorkspaceDependencies(){
		let dependencyArr = [ this.fetchSlackWorkspaces.perform() ];
		let slackWSId = this.model.additionalConfig.slack.workspace_id;
		this.isEditAnnouncement && dependencyArr.push(this.fetchSlackGroups.perform(slackWSId));
		return dependencyArr;
	}

	getOnLoadDependencies(dependencyArr){
		dependencyArr = dependencyArr || [];
		dependencyArr = [...dependencyArr, ...this.multiWorkspaceDependencies];
		return dependencyArr;
	}

	onSlackWSChange(value){
		this.updateModelSlackChannelIds([]);
		this.fetchSlackGroups.perform(value);
	}

	@action
	onSlackWSSuccess(slackWSResponse){
		let slackWorkspaces = slackWSResponse?.workspaces || [];

		if(slackWorkspaces.length){
			this.updateSlackWorkspacesSchema(slackWorkspaces);
		}
	}

	@action
	onSlackGroupsSuccess(slackGroupsResponse){
		let slackGroups = slackGroupsResponse?.slack_groups || [];

		if(slackGroups.length){
			this.updateSlackGroupsSchema(slackGroups);
		}
	}

	@(task(function *(){
		const params = new URLSearchParams({ user_email: this.currentUser.userEmail });
		const slackWSUrl = `${SLACK_WS_ENDPOINT}?${params.toString()}`;
		yield this.fetch.request(slackWSUrl)
			.then(this.onSlackWSSuccess.bind(this))
			.catch(error=>console.error(error)); // eslint-disable-line no-console

	})).drop() fetchSlackWorkspaces;

	@(task(function *(workspceId){
		let groupsUrl = `${SLACK_GROUPS_ENDPOINT}`;
		if(workspceId){
			let params = new URLSearchParams({ workspace_id: workspceId });
			groupsUrl =`${SLACK_GROUPS_ENDPOINT}?${params.toString()}`;
		}

		yield this.fetch.request(groupsUrl)
			.then(this.onSlackGroupsSuccess.bind(this))
			.catch(error=>console.error(error)); // eslint-disable-line no-console

	})).drop() fetchSlackGroups;
}
