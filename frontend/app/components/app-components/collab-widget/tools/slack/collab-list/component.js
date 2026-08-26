import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { getMemberText } from 'freshservice/utils/collab-widget';
import { APP_LIST } from 'freshservice/constants/collaboration';
import { OPERATION_NOT_ALLOWED } from 'freshservice/constants/collaboration';
import { isITWorkspaceType } from 'freshservice/utils/workspace';

export default class SlackCollabList extends Component {
	@tracked isSliderVisible = false;
	@tracked failedUsers;
	@tracked showFailedUserToaster = false;
	@tracked failedUserSliderVisible = false;
	@tracked threadToImport;
	@tracked isImportSliderVisible = false;
	@tracked isAuthInfoLoading = false;
	@tracked removePopupVisible = false;
	@tracked threadToRemove;
	@tracked authStatus;

	@service intl;
	@service flashMessages;
	@service fetch;
	@service slackCollaboration;
	@service store;
	@service currentUser;
	@service currentAccount;
	@service workspaces;

	constructor() {
		super(...arguments);
		this.loadCollabList.perform();
	}

	get collabList() {
		return this.store.peekAll('slack-collaboration').rejectBy('isDeleted');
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

	get app() {
		return APP_LIST.find(app => app.key === this.args.channel);
	}

	get hasProPlan() {
		return ['Pro', 'Enterprise', 'BusinessTeamPro'].includes(this.currentAccount.subscription.subscription_plan);
	}

	get isAuthRequired() {
		return !this.authStatus?.slack?.oauth_done;
	}

	loadUserInfo() {
		if(!this.isAuthInfoLoading) {
			this.isAuthInfoLoading = true;
			this.fetch.request('servicebot/channel-user').then(response => {
				if(response?.slack) {
					this.authStatus = response
				}
				else {
					throw new Error(OPERATION_NOT_ALLOWED)
				}
			}).catch(() => {
				this.isSliderVisible = false;
				this.flashMessages.danger(this.intl.t('fs.collaborate.collab_widget.channel_user_err', {app: "Slack"}), {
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
		yield this.slackCollaboration.getCollabListAPI(requestParams).then(res => {
			this.store.pushPayload({
				'slack-collaboration': res
			});
		}).catch(err => {
			this.flashMessages.danger(err);
		})
		;
	}).drop())
	loadCollabList;

	@action toggleSlider() {
		this.isSliderVisible = !this.isSliderVisible
		if(this.isSliderVisible) {
			this.loadUserInfo();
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
		};
		this.slackCollaboration.removeCollabThread(requestParams).then(() => {
			this.flashMessages.success(this.intl.t('fs.collaborate.collab_widget.remove.remove_success', {channel: this.threadToRemove.realmChannelName}), {htmlSafe: true});
			this.threadToRemove.deleteRecord();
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
	computeMemberText(members, count) {
		return getMemberText(members, count, this.intl);
	}

	@action toggleImportSlider(threadToImport) {
		if(threadToImport) {
			this.loadUserInfo();
			this.threadToImport = threadToImport;
			this.isImportSliderVisible = true;
		} else {
			this.threadToImport = null;
			this.isImportSliderVisible = false;
		}
	}

	@action
	showFailedUsers(users) {
		this.failedUsers = users;
		this.showFailedUserToaster = true;
	}

	@action
	closeFailedUserToaster() {
		this.showFailedUserToaster = false;
	}

	@action
	showFailedUserSlider() {
		this.failedUserSliderVisible = true;
		this.closeFailedUserToaster();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.store.unloadAll('slack-collaboration');
	}
}
