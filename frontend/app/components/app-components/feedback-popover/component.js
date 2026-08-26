import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import {
	FeedbackSentiments
} from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';
import { LEARN_MORE_LINK } from 'freshservice/constants/admin/assignment-policies';

export default class AppComponentsFeedbackPopoverComponent extends Component {
	@service('freddy/freddy-feedback') freddyFeedback;
	@service currentUser;

	THANK_YOU_BANNER_TIMEOUT = 2000;
	FEEDBACK_SENTIMENTS = FeedbackSentiments;
	LEARN_MORE_LINK = LEARN_MORE_LINK;

	@tracked feedbackSubmitted = false;
	@tracked feedbackVote = null; // FeedbackSentiments.POSITIVE or FeedbackSentiments.NEGATIVE
	@tracked showThankYouBanner = false;
	@tracked showDownvoteReasons = false;
	@tracked isPopoverOpen = false;

	hasCheckedExistingFeedback = false;

	get popoverSide() {
		return this.currentUser.isRtl ? 'bottom-end' : 'bottom-start';
	}

	get feedbackVoteClass() {
		if (this.feedbackVote === FeedbackSentiments.POSITIVE) {
			return 'upvoted';
		} else if (this.feedbackVote === FeedbackSentiments.NEGATIVE) {
			return 'downvoted';
		}
		return '';
	}

	get hidePopoverOn() {
		// Don't close popover on mouse leave when user is selecting downvote reasons
		if (this.showDownvoteReasons || this.submitFeedback.isRunning) {
			return 'none';
		}
		return 'mouseleave';
	}

	@(task(function* () {
		const feedbackDetails = yield this.freddyFeedback.fetchFeedback({
			featureType: this.args.featureType,
			contextIds: [this.args.contextId],
			parentContextId: this.args.parentContextId,
			userId: this.currentUser.userId
		});

		if (feedbackDetails?.length > 0) {
			// One user can only give feedback once per skill per ticket
			this.feedbackSubmitted = true;
		}

		this.hasCheckedExistingFeedback = true;
	}).drop()) checkExistingFeedback;

	@action
	onPopoverShow() {
		if (!this.hasCheckedExistingFeedback) {
			this.checkExistingFeedback.perform();
		}
	}

	@action
	handleFeedbackVote(vote) {
		this.feedbackVote = vote;

		if (vote === FeedbackSentiments.POSITIVE) {
			this.submitFeedback.perform(FeedbackSentiments.POSITIVE);
		} else if (vote === FeedbackSentiments.NEGATIVE) {
			// Downvote: Show reasons selection
			this.showDownvoteReasons = true;
		}
	}

	@action
	onDownvoteSubmitted(reasons) {
		// Submit the downvote feedback with reasons
		this.submitFeedback.perform(FeedbackSentiments.NEGATIVE, reasons);
	}

	@(task(function* (sentiment, reasons = null) {
		const { reasons: processedReasons, comment } = this.freddyFeedback.processDownvoteReasons(reasons);

		const metadata = {
			context_id: +this.args.contextId,
			parent_context_id: +this.args.parentContextId,
			...(this.args.context && { parent_context_type: this.args.context }),
			...(processedReasons && { selected_feedback: processedReasons }),
			...(comment && { additional_feedback: comment })
		};

		// Submit feedback using the service
		yield this.freddyFeedback.submitFeedback({
			featureType: this.args.featureType,
			sentiment,
			metadata,
			onSuccess: () => this.showSuccessState()
		});

	}).drop()) submitFeedback;

	showSuccessState() {
		this.showThankYouBanner = true;
		this.isPopoverOpen = true;
		this.feedbackSubmitted = true;
		this.showDownvoteReasons = false;

		// Hide banner after timeout
		setTimeout(() => {
			this.showThankYouBanner = false;
		}, this.THANK_YOU_BANNER_TIMEOUT);
	}

	@action
	handleOutsideClick() {
		this.isPopoverOpen = false;

		// Reset vote state (if user clicks outside during downvote reason selection, we close popover and revert back to previous state before user clicked downvote)
		this.showDownvoteReasons = false;
		this.feedbackVote = null;
	}
}
