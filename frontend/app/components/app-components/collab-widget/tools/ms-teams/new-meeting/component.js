import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { validator, buildValidations } from 'ember-cp-validations';
import EmberObject from '@ember/object';
import { getOwner } from '@ember/application';
import { APP_LIST } from 'freshservice/constants/collaboration';

function channelValidator(value, options) {
	let intl = options.currentContext.intl;
	let inputValue = value && value.toLowerCase();
	if (/["\\]/.test(inputValue) || inputValue.replace(/-|_/g,'')?.length < 1) {
		return intl.t('fs.collaborate.collab_widget.meeting.new_channel_name_error');
	}
	return true;
}


class FormScope {
	@tracked showErrorMessage = false;
}

class SelectedUsers {
	@tracked selectedAppUsers = [];
	@tracked selectedAgentGroups = [];
}

export default class NewMeeting extends Component {
	@service flashMessages;
	@service collaboration;
	@service currentAccount;
	@service intl;
	@service store;
	@service('agents-groups') agentsGroupsService;

	@tracked meetingFormModel;
	@tracked userCountError;
	@tracked formScope = new FormScope();
	@tracked selectedUsers = new SelectedUsers();

	constructor() {
		super(...arguments);
		this.createFormModel();
	}

	get app() {
		return APP_LIST.find(app => app.key === 'ms_teams');
	}

	get isMeetingSupported() {
		const version = Number(this.currentAccount.installedApps?.msteams?.version?.slice(1) || "");
		return version >= 4;
	}

	get workspaceId() {
		return this.args.contextObject.workspaceId
	}

	createFormModel() {
		let validations = buildValidations({
			subject: {
				validators: [
					validator('presence', { presence: true, ignoreBlank: true }),
					validator('length', { min: 2 }),
					validator(channelValidator, {
						currentContext: this,
					}),
				],
			},
		});
		const subject = (this.args.contextObject?.humanDisplayId + ' - ' + this.args.contextObject?.subject).substring(0, 255);
		let formObject = { subject };
		this.meetingFormModel = EmberObject.extend(formObject)
			.extend(validations)
			.create(getOwner(this).ownerInjection());
	}

	displayValidationErrors() {
		if (!this.formScope.showErrorMessage) {
			this.formScope.showErrorMessage = true;
		}
	}

	validateMaxUserCount() {
		let userCount = this.selectedUsers.selectedAppUsers.length;
		this.selectedUsers.selectedAgentGroups.forEach((agentGroup) => {
			userCount = userCount + agentGroup.agentIds.length;
		})
		this.userCountError = userCount > 100;
		return !this.userCountError;
	}

	@action
	async startMeeting() {
		try {
			this.displayValidationErrors();
			this.meetingFormModel.validate();
			if (this.meetingFormModel.validations.isValid && this.validateMaxUserCount()) {
				this.args.showSliderLoader(true);
				const request = {
					tool: 'ms_teams',
					context: this.args.context,
					context_id: this.args.contextId,
					title: this.meetingFormModel.subject,
					agent_ids: this.selectedUsers.selectedAgentGroups.flatMap(
						(agentGroup) => agentGroup.agentIds
					),
					agent_emails: this.selectedUsers.selectedAppUsers.map((user) => user.email)
				};

				const meeting = await this.collaboration.createMeeting(
					request
				);
				if (meeting.failed?.length) {
					let messagesList = [
						{
							text: this.intl.t("fs.collaborate.collab_widget.meeting.failed_user_toaster_msg"),
						},
						{
							link: {
								text: this.intl.t("fs.collaborate.collab_widget.meeting.view_failed_emails"),
								action: () => this.args.showFailedUsers(meeting.failed),
							}
						}
					];
					this.flashMessages.warning(null, { messages: messagesList, sticky: true, class: `flash-failed-emails` });
				}
				this.args.closeModal({newMeeting: meeting});
				window.open(meeting.meeting_link, '_blank', 'noopener')
			}
		} catch (err) {
			this.flashMessages.danger(err);
		} finally {
			this.args.showSliderLoader(false);
		}
	}

	@action
	getUsers(searchTerm) {
		return this.collaboration.getUsers(searchTerm);
	}

	@action
	onChangeAgentgroupselector() {
		this.validateMaxUserCount();
	}
}
