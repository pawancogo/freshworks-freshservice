import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import TimeUtil from 'freshservice/utils/time-util';
import {
	MEETINGS_LIMIT,
	RTS_CHANNEL_TYPE,
} from 'freshservice/constants/app-components/collab-widget/zoom';

/**
 * This component created to create, list and delete the meetings. Included some logic for validation
 */
export default class CollabWidgetToolsZoomMeetingList extends Component {
	@service intl;
	@service store;
	@service flashMessages;
	@service currentUser;
	@service moment;
	@service dateTimeFormats;
	@service('sockets.details-page-communications-rts')
	detailsPageCommunicationsRts;

	@reads('args.source') source;
	@reads('args.meetingsList') meetingsList;

	@tracked isTranscriptImportModalVisible = false;
	@tracked selectedMeetingDetails = {};

	liveMeetingsLimit = MEETINGS_LIMIT['live_meetings_limit_exceeded'];
	canDeleteMeeting = this.currentUser.hasScopedAbilities(
		['delete_meeting'],
		this.source
	);

	/**
	 * Show the reload button once RTS changes found
	 */
	get showRefreshNotification() {
		const zoomMeetingUpdates = this.detailsPageCommunicationsRts.updates.zoom;
		return zoomMeetingUpdates?.visible && zoomMeetingUpdates?.updatesCount > 0;
	}

	/**
	 * Get live count to check exceed limit
	 */
	get isLiveMeetingsCountExceedLimit() {
		let liveMeetingsCount = 0;
		return (
			this.meetingsList?.any((meetingDetails) => {
				if (meetingDetails.zoomMeetingInfo.status === 'started') {
					liveMeetingsCount++;
				}
				return liveMeetingsCount >= this.liveMeetingsLimit;
			}) || false
		);
	}

	/**
	 * Notification details to show the reload icon
	 */
	get notificationLabel() {
		const zoomMeetingUpdates = this.detailsPageCommunicationsRts.updates.zoom;
		const count = zoomMeetingUpdates?.updatesCount ?? 0;

		return this.intl.t('fs.communications.zoom.meeting.refresh_message', {
			count,
		});
	}

	/**
	 * Get the overlay class to show the blur view
	 */
	get overlayClass() {
		if (this.args.isListLoading) {
			return 'is-loading-spinner';
		}
		if (this.showRefreshNotification) {
			return 'has-updates';
		}
		return '';
	}

	/**
	 * This is used to get meeting diable status
	 * @param {Object} meetingDetails
	 * @param {Number} index
	 * @returns
	 */
	@action
	canMeetingDisabled(meetingDetails, index) {
		const status = meetingDetails?.zoomMeetingInfo?.status;
		return (
			status === 'ended' ||
			(index >= this.liveMeetingsLimit && this.isLiveMeetingsCountExceedLimit)
		);
	}

	/**
	 * Returns the flags for the meeting actions
	 * @param {Number} index
	 * @param {Object} meetingDetails
	 * @returns
	 */
	@action
	getMeetingActionsFlags(index, meetingDetails) {
		const status = meetingDetails?.zoomMeetingInfo?.status;
		const canDelete = this.canDelete(meetingDetails);
		const canCopy = this.canCopy(index);
		const canShowActions = status !== 'ended' && (canDelete || canCopy);
		return {
			canShowActions,
			canCopy,
			canDelete,
		};
	}

	/**
	 * It is return true/false to hide/show delete option.
	 * This function will check the user access and meeting status should not started
	 * @param {Object} meetingDetails
	 * @returns
	 */
	@action
	canDelete(meetingDetails) {
		return (
			this.canDeleteMeeting &&
			meetingDetails.zoomMeetingInfo.status !== 'started'
		);
	}

	/**
	 * It will return true/false to hide/show copy invite option
	 * @param {Number} index
	 * @returns
	 */
	@action
	canCopy(index) {
		return (
			!this.isLiveMeetingsCountExceedLimit || index < this.liveMeetingsLimit
		);
	}

	/**
	 * Refresh the zoom meeting list once clicked refresh
	 */
	@action
	onRefreshClicked() {
		this.args?.getMeetingList.perform();
	}

	/**
	 * Hide refresh notification after clicked close button
	 */
	@action
	hideNotification() {
		const updateDetails = this.detailsPageCommunicationsRts.updates;
		const zoomMeetingUpdates = updateDetails.zoom;
		this.detailsPageCommunicationsRts.updates = {
			...updateDetails,
			zoom: {
				...zoomMeetingUpdates,
				visible: false,
			},
		};
	}

	/**
	 * Show toaster message once copied list
	 */
	@action
	onSuccessCopyLink() {
		this.flashMessages.success(
			this.intl.t('fs.communications.zoom.meeting.copy_success_message')
		);
	}

	/**
	 * Action to delete a meeting list item and refresh the list
	 * @param {Object} meetingDetails
	 */
	@action
	async onDeleteMeeting(meetingDetails) {
		const sourceId = this.source.id;
		const sourceType = this.source.constructor.modelName;
		try {
			await meetingDetails.destroyRecord({
				adapterOptions: {
					sourceId,
					channelType: RTS_CHANNEL_TYPE,
					sourceType,
				},
			});
			this.args.onDeleteMeeting();
			this.flashMessages.success(
				this.intl.t('fs.communications.zoom.meeting.delete_success_message')
			);
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * Returns a formatted string representing the given date and time
	 * @param {Object} meetingDetails
	 * @returns {String} formatted date
	 */
	@action
	meetingDateFormatted(dateTime) {
		const format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
		return TimeUtil.formatDate(dateTime, format, this.moment);
	}

	/**
	 * Returns boolean to hide/show transcript icon
	 * @param {Boolean} transcriptCount
	 * @returns
	 */
	@action
	showTranscriptIcon(transcriptCount = 0) {
		return transcriptCount > 0;
	}

	/**
	 * Returns an array of objects containing meeting credentials
	 * Each object includes a label, value, CSS class name, and test ID for display purposes.
	 * @param {Object} zoomMeetingInfo - The Zoom meeting information.
	 * @returns {Array<Object>} An array of credential objects for the meeting.
	 */
	@action
	meetingCredentials(zoomMeetingInfo) {
		return [
			{
				label: this.intl.t('fs.communications.zoom.meeting.id'),
				value: zoomMeetingInfo.meetingId,
				className: 'meeting-id',
				testId: 'meeting-id',
			},
			{
				label: this.intl.t('fs.communications.zoom.meeting.passcode'),
				value: zoomMeetingInfo.meetingPassword || '--',
				className: 'meeting-password',
				testId: 'meeting-password',
			},
		];
	}

	/**
	 * Hide/show transcript import modal
	 */
	@action
	onViewTranscript(meetingDetails) {
		this.selectedMeetingDetails = meetingDetails;
		this.isTranscriptImportModalVisible = true;
	}

	/**
	 * Hide import modal
	 */
	@action
	closeImportCommunicationModal() {
		this.isTranscriptImportModalVisible = false;
	}

	/**
	 * Handles the import of a recent conversation.
	 * This action updates the conversation list with the provided recent conversation.
	 * updates the store with the new communication data, and updates the conversation list.
	 * @param {Object} responseData - The conversation to be imported.
	 */
	@action
	onImport(responseData) {
		this.store.pushPayload({ conversation: responseData.communication });
		const recentConversation = this.store.peekRecord(
			'conversation',
			responseData.communication.id
		);
		this.args.updateConversationList(recentConversation);
	}
}
