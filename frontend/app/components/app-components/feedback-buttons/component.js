import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import {
	FeedbackButtonStates,
	FeedbackSentiments
} from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';
import { getEnvValue } from 'freshservice/utils/common';

export default class FeedbackButtons extends Component {
	/** Translations */
	tKeyBase = 'fs.feedback_buttons';
	tKeys = {
		tooltips: {
			similar: `${this.tKeyBase}.tooltips.similar`,
			similarSelected: `${this.tKeyBase}.tooltips.similar_selected`,
			notSimilar: `${this.tKeyBase}.tooltips.not_similar`,
			notSimilarSelected: `${this.tKeyBase}.tooltips.feedback_thanks_message`
		}
	};

	@service('freddy/freddy-feedback') freddyFeedback;
	@service flashMessages;
	@service intl;

	STATES = FeedbackButtonStates; // Enum of possible states

	/** State, as applied by the user on click action */
	@tracked appliedState = null;
	@tracked canShowPopover = false;
	@tracked canShowThankyouBanner = false;

	/** Attach a unique id to each button, if needed for future discernment */
	get uniqueId() {
		return this.args.id || this.args.entityId;
	}

	get isUpvoted() {
		return this.state === this.STATES.UPVOTED;
	}
	get isDownvoted() {
		return this.state == this.STATES.DOWNVOTED;
	}
	get isUpOrDownvoted() {
		return this.isUpvoted || this.isDownvoted;
	}

	/** INPUT: ID of parent ticket in which similar tickets are listed */
	get parentEntityId() {
		return this.args.parentEntityId?.toString() || '';
	}

	/** INPUT: ID of each similar ticket suggested, in which feedback is shown */
	get entityId() {
		return this.args.entityId?.toString() || '';
	}

	/**
	 * The upvoted/downvoted state loaded from API
	 * feedbacksList is fetched from service (universal list of feedbacks across app)
	 * On page load, we fetch feedbacks for everything in that page from API
	 * Post that fetch, when updated, if this button's id is present in that list, update the initialState
	 */
	get initialState() {
		let initialState = this.STATES.DEFAULT;

		if (!this.appliedState) {
			this.freddyFeedback.feedbacks.forEach((feedback) => {
				if (
					feedback.entityId?.toString() === this.entityId &&
					feedback.parentEntityId?.toString() === this.parentEntityId
				) {
					if (feedback.sentiment === FeedbackSentiments.POSITIVE) {
						initialState = this.STATES.UPVOTED;
					} else if (feedback.sentiment === FeedbackSentiments.NEGATIVE) {
						initialState = this.STATES.DOWNVOTED;
					}
				}
			});
		}

		return initialState;
	}

	/**
	 * If user has clicked, show that state
	 * Else, show the previously set state loaded from API on load
	 * Else, default state
	 */
	get state() {
		return this.appliedState || this.initialState || this.STATES.DEFAULT;
	}

	/**
	 * upvoted/downvoted class wrapper. Disabling logic is in scss.
	 */
	get containerClass() {
		if (this.isUpvoted) {
			return 'upvoted';
		} else if (this.isDownvoted) {
			return 'downvoted';
		}

		return '';
	}

	/** TOOLTIP: In upvote button, if upvoted show "You found similar", if default state show "Similar", if downvoted ignore */
	get upvoteTooltip() {
		if(this.isSTSFeedback) {
			if (this.isUpvoted) {
				return this.tKeys.tooltips.similarSelected;
			} else if (!this.isUpOrDownvoted) {
				return this.tKeys.tooltips.similar;
			}
		} else if(this.args?.thumbsUpTooltipText) {
			return this.args?.thumbsUpTooltipText;
		}
		return '';
	}

	get upvoteAriaLabel() {
		if (this.isUpvoted) {
			return this.tKeys.tooltips.similarSelected;
		} else {
			return this.tKeys.tooltips.similar;
		}
	}

	/** TOOLTIP: In downvote button, if downvote show "You found not similar", if default state show "Not similar", if upvoted ignore */
	get downvoteTooltip() {
		if(this.isSTSFeedback) {
			if (this.isDownvoted) {
				return this.tKeys.tooltips.notSimilarSelected;
			} else if (!this.isUpOrDownvoted) {
				return this.tKeys.tooltips.notSimilar;
			}
		} else if(this.args?.thumbsDownTooltipText) {
			return this.args?.thumbsDownTooltipText;
		}

		return '';
	}

	/** Safe tooltip text that only returns non-empty strings */
	get safeUpvoteTooltipText() {
		const tooltipKey = this.upvoteTooltip;
		return tooltipKey ? this.intl.t(tooltipKey) : "";
	}

	get safeDownvoteTooltipText() {
		const tooltipKey = this.downvoteTooltip;
		return tooltipKey ? this.intl.t(tooltipKey) : "";
	}

	get downvoteAriaLabel() {
		if (this.isDownvoted) {
			return this.tKeys.tooltips.notSimilarSelected;
		} else {
			return this.tKeys.tooltips.notSimilar;
		}
	}

	get isSTSFeedback() {
		return this.args.feedbackType === 'similar-tickets-suggestions';
	}

	get canShowDownvotePopover() {
		return this.canShowPopover && !this.isSTSFeedback;
	}

	// TODO: Remove this
	@action
	onError(errorMessage) {
		this.flashMessages.danger(errorMessage);
	}

	displayThankyouBanner = () => {
		this.canShowThankyouBanner = true;
		// Hide after 2s (100ms in test) and then clear feedback
		setTimeout(() => {
			this.canShowThankyouBanner = false;
			this.freddyFeedback.clearFeedbackValues();
		}, getEnvValue({ prod: 2000, test: 100 }));
	}

	/** On click of upvote icon */
	upvote = () => {
		if (!this.appliedState) {
			this.appliedState = this.STATES.UPVOTED;

			if (this.isSTSFeedback) {
				this.freddyFeedback.vote(
					this.args.entityId,
					+this.args.parentEntityId,
					FeedbackSentiments.POSITIVE
				);
			} else {
				this.freddyFeedback.setTextFeedback(FeedbackSentiments.POSITIVE);
				this.displayThankyouBanner();
			}

		}
	};

	/** On click of downvote icon */
	downvote = () => {
		if (!this.appliedState) {
			this.appliedState = this.STATES.DOWNVOTED;

			if (this.isSTSFeedback) {
				this.freddyFeedback.vote(
					this.args.entityId,
					+this.args.parentEntityId,
					FeedbackSentiments.NEGATIVE,
					this.args.onDownvote
				);
			} else {
				this.canShowPopover = true;
			}
		}
		this.canShowPopover = true;
	};

	submitedReason = (reasons) => {
		this.freddyFeedback.setTextFeedback(FeedbackSentiments.NEGATIVE, reasons);
		this.canShowPopover = false;
		this.displayThankyouBanner();
	}

	@action
	closeDownvotePopover() {
		this.canShowPopover = false;
		this.args.onPopoverClose?.();
	}

	handleOutsideClick = () => {
		const trigger = document.getElementById("fs-feedback-buttons");
		if (trigger && !trigger.contains(event.target) && this.canShowDownvotePopover) {
			this.closeDownvotePopover();
		}
	}

}
