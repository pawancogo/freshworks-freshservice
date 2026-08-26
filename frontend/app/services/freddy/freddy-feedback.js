import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import {
	FeedbackFeatureType,
	FeedbackEndpoint,
	TEXT_FEEDBACK_ENDPOINT
} from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';
import { OTHER_REASON } from 'freshservice/constants/freddy-feedback/downvote-reasons';
export default class FeedbackService extends Service {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service currentAccount;

	@tracked feedbacks = [];
	@tracked downvotedTicketList = [];
	@tracked similarTicketsCountOnDownvote = null;
	@tracked featureType = null;
	@tracked generatedTextId;
	@tracked moduleId = null;
	@tracked moduleName = null;

	lastDownvotedEntityId = null; // To remove the id from current list

	/**
	 * Clears the current feedback values
	 * Resets `generatedTextId`, `featureType`, `moduleId`, and `moduleName` to null
	 */
	clearFeedbackValues() {
		this.generatedTextId = null;
		this.featureType = null;
		this.moduleId = null;
		this.moduleName = null;
	}

	/**
	 * Sets feedback metadata for the current session
	 *
	 * @param {String} id ID of generated text to associate the feedback with
	 * @param {String} type Type of feedback (e.g., SUMMARY_GENERATOR, REPLY_GENERATOR)
	 * @param {Number|String} moduleId ID of the module (e.g., ticket display_id)
	 * @param {String} moduleName Name of the module (e.g., 'Ticket')
	 */
	setFeedbackValues(id, type, moduleId = null, moduleName = null) {
		this.generatedTextId = id;
		this.featureType = type;
		this.moduleId = moduleId;
		this.moduleName = moduleName;
	}

	/**
	 * Submits sentiment feedback for generated text
	 *
	 * @param {String} sentiment 'positive' (upvote) or 'negative' (downvote)
	 * @param {Array} downvoteReasons Array of selected downvote reason objects
	 *  - id: reason identifier
	 *  - reasonTitle: additional feedback text (if OTHER_REASON is selected)
	 *
	 * If OTHER_REASON is present, `additional_feedback` is also sent.
	 * Displays error flash message if request fails.
	 */
	async setTextFeedback(sentiment, downvoteReasons) {
		const { reasons, comment } = this.processDownvoteReasons(downvoteReasons);

		const feedbackRequest = {
			method: 'POST',
			body: {
				sentiment: sentiment,
				feedback_type: this.featureType,
				prompt_io_trace_id: this.generatedTextId,
				...(reasons ? { selected_feedback: reasons } : {}),
				...(comment ? { additional_feedback: comment } : {}),
				...(this.moduleId ? { module_id: this.moduleId } : {}),
				...(this.moduleName ? { module_name: this.moduleName } : {}),
			}
		};
		try {
			await this.fetch.request(TEXT_FEEDBACK_ENDPOINT, feedbackRequest, true);

		} catch (error) {
			const genericError = this.intl.t('fs.errors.something_went_wrong');
			const errorMessage = error?.message || genericError;
			this.flashMessages.danger(errorMessage);
		}
	}

	/**
	 * On click of upvote/downvote in STS page
	 *
	 * @param {*} entityId ID of the suggested ticket
	 * @param {*} parentEntityId ID of the ticket in which STS are listed
	 * @param {*} sentiment upvote=positive, downvote=negative
	 * @param {*} onSuccess Callback on api success
	 */
	vote(entityId, parentEntityId, sentiment, onSuccess) {
		if(entityId && parentEntityId && sentiment){
			const newFeedback = { entityId, parentEntityId, sentiment };
			this.feedbacks = [...this.feedbacks, newFeedback];

			const metadata = {
				context_id: +entityId,
				parent_context_id: +parentEntityId
			};

			const successCallback = () => {
				if (sentiment === 'negative') {
					this.lastDownvotedEntityId = entityId;
					this.downvotedTicketList.push(entityId);
				}

				onSuccess?.();
			};

			this.submitFeedback({ featureType: FeedbackFeatureType.STS, sentiment, metadata, onSuccess: successCallback });
		}
	}

	/**
	 * Feedback submission for STS, skills
	 *
	 * @param {Number|String} featureType Feature type from FeedbackFeatureType enum
	 * @param {*} sentiment upvote=positive, downvote=negative
	 * @param {Object} metadata Metadata object containing context and feedback details
	 * @param {*} onSuccess Callback on api success
	 */
	async submitFeedback({ featureType, sentiment, metadata, onSuccess }) {
		const submitFeedbackRequest = {
			method: 'POST',
			body: {
				sentiment: sentiment,
				feature_type: featureType,
				metadata: metadata
			}
		};

		try {
			await this.fetch.request(FeedbackEndpoint, submitFeedbackRequest, true);

			onSuccess?.();
		} catch (error) {
			const genericError = this.intl.t('fs.errors.something_went_wrong');
			const errorMessage = error?.message || genericError;
			this.flashMessages.danger(errorMessage);
		}
	}

	/**
	 * On STS page load, fetch the upvoted/downvoted statuses of all the suggestions visible
	 *
	 * @param {*} ticketIds IDs of all suggested tickets (max possible 30, no pagination)
	 * @param {*} parentEntityId ID of the ticket in which STS are listed
	 */
	async fetchFeedbacksForIds(ticketIds, parentEntityId) {
		try {
			const featureType = FeedbackFeatureType.STS;
			const contextIds = ticketIds.join(',');

			const params = new URLSearchParams({
				feature_type: featureType,
				context_id: contextIds,
				parent_context_id: parentEntityId
			});

			const url = `${FeedbackEndpoint}?${params.toString()}`;
			const response = await this.fetch.request(url, { method: 'GET' }, true);
			const feedbackDetails = await response.json();

			if (feedbackDetails.length) {
				feedbackDetails?.forEach((feedback) => {
					this.feedbacks = [
						...this.feedbacks,
						{
							entityId: feedback.context_id,
							parentEntityId: feedback.parent_context_id,
							sentiment: feedback.sentiment
						}
					];
				});
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * Retrieves existing feedback submissions for the specified feature type and entity IDs
	 *
	 * @param {Number|String} featureType Feature type from FeedbackFeatureType enum
	 * @param {Array} contextIds Array of context IDs
	 * @param {Number|String} parentContextId Parent context ID
	 * @param {Number|String} userId User ID
	 * @returns {Promise<Array>} Array of feedback details
	 */
	async fetchFeedback({ featureType, contextIds, parentContextId, userId }) {
		try {
			const contextIdsString = contextIds.join(',');

			const params = new URLSearchParams({
				feature_type: featureType,
				context_id: contextIdsString,
				parent_context_id: parentContextId,
				user_id: userId
			});

			const url = `${FeedbackEndpoint}?${params.toString()}`;
			const response = await this.fetch.request(url, { method: 'GET' }, true);
			const feedbackDetails = await response.json();

			return feedbackDetails || [];
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * Processes downvote reasons into API format
	 *
	 * @param {Array} downvoteReasons Array of selected downvote reason objects
	 * @returns {Object} Object containing reasons and comment for API
	 */
	processDownvoteReasons(downvoteReasons) {
		let reasons, comment;

		if (downvoteReasons?.length) {
			reasons = downvoteReasons.map(reason => reason.id).join(',');
			const otherReason = downvoteReasons.find(reason => reason.id === OTHER_REASON);
			if (otherReason) {
				comment = otherReason.reasonTitle;
			}
		}

		return { reasons, comment };
	}
}
