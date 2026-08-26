import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { APP_LIST } from 'freshservice/constants/collaboration';
import { OPERATION_NOT_ALLOWED, MS_TEAMS_AUTHORISED_STATUS } from 'freshservice/constants/collaboration';
import { isITWorkspaceType } from 'freshservice/utils/workspace';

export default class MsTeamsTabContent extends Component {
	@tracked isSliderVisible = false;
	@tracked isImportSliderVisible = false;
	@tracked threadToImport;
	@tracked authStatus;
	@tracked isAuthInfoLoading;
	@tracked showMore = false;
	@tracked removePopupVisible = false;
	@tracked threadToRemove;
	@tracked meetings = [];
	@tracked unVerifiedUsersList;
	@tracked unVerifiedUserSliderVisible = false;

	@service store;
	@service intl;
	@service collaboration;
	@service flashMessages;
	@service currentUser;
	@service fetch;
	@service currentAccount;
	@service workspaces;



	constructor() {
		super(...arguments);
		this.loadCollabList.perform();
		this.loadMeetingList.perform();
	}

	get collabList() {
		return this.store.peekAll('ms-teams-collaboration').rejectBy('isDeleted');
	}

	get displayList() {
		return this.showMore ? this.collabList : this.collabList.slice(0, 2);
	}

	get app() {
		return APP_LIST.find(app => app.key === this.args.channel);
	}

	get teamsVersion() {
		return Number(this.currentAccount.installedApps?.msteams?.version?.slice(1) || 0);
	}

	get isBotV3() {
		return this.teamsVersion >= 3;
	}

	get isBotV4() {
		return this.teamsVersion >= 4;
	}

	get hasProPlan() {
		return ['Pro', 'Enterprise', 'BusinessTeamPro'].includes(this.currentAccount.subscription.subscription_plan);
	}


	get isITWorkspace() {
		return isITWorkspaceType(this.workspaces.getWorkspaceObjectById(this.args.source.workspaceId));
	}

	get userCannotModify() {
		return this.currentUser.isAssumedUser || (this.currentUser.isBusinessAgent && this.isITWorkspace)
	}

	get isCollabLimitReached() {
		return this.collabList.length > 49;
	}

	get isAuthRequired() {
		if(this.authStatus)  {
			let hasUserAuthorised = MS_TEAMS_AUTHORISED_STATUS.includes(this.authStatus.ms_teams?.status);
			if (!hasUserAuthorised) {
				return true
			} else {
				let maxCollabTeamsVersion = 4;
				let authorisedBotVersion = Number(this.authStatus.ms_teams.version) || 0;
				return (authorisedBotVersion < this.teamsVersion) && (authorisedBotVersion < maxCollabTeamsVersion);
			}
		}

		return true
	}

	get channelCreateEnabled() {
		return this.args.additionalInfo?.allow_channel_creation;
	}
	
	@(task(function* () {
		const requestParams = {
			context_id: this.args.contextId,
			context: this.args.context,
			tool: this.args.channel
		};
		yield this.collaboration.getCollabListAPI(requestParams).then(res => {
			this.store.pushPayload({
				'ms-teams-collaboration': res
			});
		}).catch(err => {
			this.flashMessages.danger(err);
		})
		;
	}).drop())
	loadCollabList;

	loadUserInfo() {
		if(!this.isAuthInfoLoading) {
			this.isAuthInfoLoading = true;
			this.fetch.request('servicebot/channel-user').then(response => {
				if(response?.ms_teams) {
					this.authStatus = response
				}
			}).catch(() => {
				this.isSliderVisible = false;
				this.flashMessages.danger(this.intl.t('fs.collaborate.collab_widget.channel_user_err', {app: "Teams"}), {
					sticky: true,
					htmlSafe: true
				})
			}).finally(() => {
				this.isAuthInfoLoading = false;
			})
		}
	}

	@(task(function* () {
		const requestParams = {
			context_id: this.args.contextId,
			context: this.args.context,
			tool: this.args.channel
		};
		yield this.collaboration.getMeetings(requestParams).then(res => {
			this.meetings = res;
		}).catch(err => {
			this.flashMessages.danger(err);
		})
		;
	}).drop())
	loadMeetingList;

	@action toggleSlider(params) {
		this.isSliderVisible = !this.isSliderVisible
		if(this.isSliderVisible) {
			this.loadUserInfo();
		}
		if (params?.newMeeting) {
			this.meetings = [{...params.newMeeting}];
		}
	}

	@action toggleImportSlider(threadToImport) {
		if(threadToImport) {
			this.isBotV4 && this.loadUserInfo();
			this.threadToImport = threadToImport;
			this.isImportSliderVisible = true;
		} else {
			this.threadToImport = null;
			this.isImportSliderVisible = false;
		}
	}

	@action showConfirmRemovePopup(threadToRemove) {
		this.removePopupVisible = !this.removePopupVisible;
		this.threadToRemove = threadToRemove;
	}

	@action onRemoveConfirm() {
		this.removePopupVisible = false;
		let requestParams = {
			tool: this.args.channel,
			thread_id: this.threadToRemove.id,
			group_id: this.threadToRemove.groupId,
			context_id: this.args.contextId,
			context: this.args.context
		}
		this.collaboration.removeCollabThread(requestParams).then(() => {
			this.threadToRemove.deleteRecord();
			this.flashMessages.success(this.intl.t('fs.collaborate.collab_widget.remove.remove_success', {channel: this.threadToRemove.realmChannelName}), {htmlSafe: true});
		}).catch(err => {
			this.flashMessages.danger(err);
		}).finally(( () => {
			this.threadToRemove = null;
		}))
	}

	@action onRemoveCancel() {
		this.removePopupVisible = false;
		this.threadToRemove = null;
	}

	@action canDelete(thread) {
		return this.currentUser.hasAbility('view_admin', this.args.source?.workspaceId) || (thread.initiator == this.currentUser.userId)
	}

	@action
	getMemberList(members, count) {
		const membersFirstName = members.map(
			(member) => member.member_user_realm_name.split(' ')[0]
		);
		if (count > 2) {
			return this.intl.t('collab_widget.channel_members_text', {
				member1: membersFirstName[0],
				member2: membersFirstName[1],
				count: count - 2,
			});
		}
		if (count > 1) {
			return this.intl.t('collab_widget.channel_two_members_text', {
				member1: membersFirstName[0],
				member2: membersFirstName[1],
			});
		}
		return membersFirstName[0] || '';
	}

	@action
	toggleShowMoreBtn() {
		this.showMore = !this.showMore;
	}

	@action
	updateShowMore() {
		if(!this.args.isVisible) this.showMore = false;
	}

	@action
	removeMeeting(meetingToRemove) {
		this.meetings = this.meetings.filter(el => el.meeting_id !== meetingToRemove.meeting_id);
	}

	@action
	showUnVerifiedUserSlider(users) {
		this.unVerifiedUsersList = users;
		this.unVerifiedUserSliderVisible = true;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.store.unloadAll('ms-teams-collaboration');
	}
}
