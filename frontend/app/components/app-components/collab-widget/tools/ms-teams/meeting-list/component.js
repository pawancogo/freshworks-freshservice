import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class MeetingList extends Component {
	@tracked copyTooltip = "fs.collaborate.collab_widget.meeting.copy_invite";
	@tracked removePopupVisible;
	@tracked meetingToRemove;

	@service intl;
	@service flashMessages;
	@service collaboration;
	@service currentUser;

	@action showConfirmRemovePopup(meeting) {
		this.removePopupVisible = !this.removePopupVisible;
		this.meetingToRemove = meeting;
	}

	@action onRemoveConfirm() {
		this.removePopupVisible = false;
		let requestParams = {
			tool: this.args.tool,
			meeting_id: this.meetingToRemove.meeting_id,
			context: this.args.context,
			context_id: this.args.contextId
		}
		this.collaboration.removeMeeting(requestParams).then(() => {
			this.flashMessages.success(this.intl.t("fs.collaborate.collab_widget.meeting.remove_success"));
			this.args.onRemoveMeeting(this.meetingToRemove);
		}).catch(err => {
			this.flashMessages.danger(err);
		}).finally(( () => {
			this.meetingToRemove = null
		}))
	}

	@action onRemoveCancel() {
		this.removePopupVisible = false;
		this.meetingToRemove = null;
	}

	@action onSuccessCopyMeeting() {
		this.copyTooltip = "fs.collaborate.collab_widget.meeting.copied";
	}

	@action onCopyButtonBlur() {
		this.timer = setTimeout(() => {
			this.copyTooltip = "fs.collaborate.collab_widget.meeting.copy_invite";
		}, 800)
	}

	willDestroy() {
		super.willDestroy(...arguments);
		clearTimeout(this.timer);
	}
}
