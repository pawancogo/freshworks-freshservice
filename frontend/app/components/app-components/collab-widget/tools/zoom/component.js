import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { A } from '@ember/array';
import {
	MEETINGS_LIMIT,
	RTS_CHANNEL_TYPE,
} from 'freshservice/constants/app-components/collab-widget/zoom';

/**
 * This component created to create, list and delete the meetings. Included some logic for validation
 */
export default class CollabWidgetToolsZoom extends Component {
	@service store;
	@service intl;
	@service flashMessages;
	@service('sockets.details-page-communications-rts')
	detailsPageCommunicationsRts;
	@reads('args.source') source;

	@tracked showAllMeetingsListModalToggle = false;
	@tracked meetingsList = A([]);
	@tracked isShowAllMeetingsLinkClicked = false;

	constructor() {
		super(...arguments);
		this.getMeetingList.perform();
	}

	/**
	 * Prepare the more meetings label with meetings count
	 */
	get moreMeetingsLabel() {
		return this.remainingMeetingsLength > 0
			? `+ ${this.intl.t('fs.communications.zoom.meeting.more_meetings', {
					count: this.remainingMeetingsLength,
			  })}`
			: '';
	}

	/**
	 * Returns the current meeting display limit based on the number of live meetings
	 * If the number of live meetings is less than or equal to the minimum limit,
	 * it returns the minimum limit for widget display
	 * Otherwise, it returns the standard widget display limit
	 * This is used to determine how many meetings should be displayed in the widget
	 */
	get displayedMeetingsLimit() {
		return this.liveMeetingsCount <=
			MEETINGS_LIMIT['widgetShowIfLiveMeetingsBelow']
			? MEETINGS_LIMIT['widgetShowIfLiveMeetingsBelow']
			: MEETINGS_LIMIT['widgetShow'];
	}

	/**
	 * Gets the number of remaining meetings
	 * (total meetings minus the number currently displayed meetings limit on the widget).
	 */
	get remainingMeetingsLength() {
		return this.meetingsCount - this.displayedMeetingsLimit;
	}

	/**
	 * A getter that returns the total number of meetings in the meeting list.
	 * This uses the meta property of the meetingsList to get the total number of meetings
	 * If the meta property is not available, it defaults to 0
	 */
	get meetingsCount() {
		return this.meetingsList?.meta?.total_items || 0;
	}

	/**
	 * Getter to return the count of live meetings with status 'started'.
	 * Filters the meetingsList array and returns the number of meetings currently in progress.
	 */
	get liveMeetingsCount() {
		return this.meetingsList.filter((meetingDetails) => {
			return meetingDetails.zoomMeetingInfo.status === 'started';
		}).length;
	}

	/**
	 * Returns the initial set of meetings based on the defined display limit.
	 * Slices the meetings list and returns only the first set, up to the limit specified.
	 * The limit is determined by 'displayedMeetingsLimit' method from MEETINGS_LIMIT
	 */
	get displayedMeetings() {
		return this.meetingsList.slice(0, this.displayedMeetingsLimit);
	}

	/**
	 * Getter to return the API running status
	 */
	get isListLoading() {
		return this.createMeeting.isRunning || this.getMeetingList.isRunning;
	}

	/**
	 * Getter to get pagination limit
	 */
	get perPage() {
		return this.isShowAllMeetingsLinkClicked
			? MEETINGS_LIMIT['meetings_limit_exceeded']
			: MEETINGS_LIMIT['widgetShow'];
	}

	/**
	 * Action to toggle the visibility of the meeting list modal
	 * Set the showAllMeetingsListModalToggle property to true, which will show the meeting list modal
	 */
	@action
	showAllMeetingsList() {
		if (!this.isShowAllMeetingsLinkClicked) {
			this.isShowAllMeetingsLinkClicked = true;
			this.getMeetingList.perform();
		}
		this.showAllMeetingsListModalToggle = true;
	}

	/**
	 *  Delete the record from meetings list
	 */
	@action
	onDeleteMeeting() {
		this.getMeetingList.perform();
	}

	/**
	 * Task to fetch the list of meetings based on the source ID and type, with error handling
	 */
	@(task(function* () {
		const sourceId = this.source.id;
		const sourceType = this.source.constructor.modelName;
		try {
			let queryParams = {
				adapterOptions: {
					sourceId,
					channelType: RTS_CHANNEL_TYPE,
					sourceType,
				},
			};
			let pageParams = { page: 1, per_page: this.perPage };
			this.meetingsList = yield this.store.query('communication', {
				...queryParams,
				...pageParams,
			});
			this.detailsPageCommunicationsRts.resetChannelUpdates('zoom');
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).restartable())
	getMeetingList;

	/**
	 * This task used to create record and refresh list. Show the toaster message for limit exceed and generic error
	 */
	@(task(function* () {
		try {
			const sourceId = this.source.id;
			const sourceType = this.source.constructor.modelName;
			let channel = this.store.createRecord('communication-channel', {
				channelType: RTS_CHANNEL_TYPE,
				notifiers: [],
			});
			let meetingResponse = this.store.createRecord('communication', {
				communicationChannels: [channel],
			});
			yield meetingResponse.save({
				adapterOptions: { sourceId, sourceType },
			});
			this.store.peekAll('communication-channel').forEach((channel) => {
				channel.rollbackAttributes();
			});
			this.getMeetingList.perform();
			this.flashMessages.success(
				this.intl.t('fs.communications.zoom.meeting.create_success_message')
			);
		} catch (error) {
			if (error?.errors?.length > 0) {
				const errorKey = `fs.communications.zoom.errors.${error.errors[0].code}`;
				let errorMessage = this.intl.exists(errorKey)
					? this.intl.t(errorKey, {
							meetingLimit: MEETINGS_LIMIT[error.errors[0].code],
					  })
					: this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMessage);
			} else {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			}
		}
	}).restartable())
	createMeeting;
}
