import { create, isVisible, clickable, text, collection, property, triggerable } from 'ember-cli-page-object';

const similarTicketItem = '[data-test-id="panel_unresolved"] [data-test-id="ticket-card"] [data-test-id="ticket-link"]';
const ticketSummaryModal = '.ticket-freddy-si-summary-modal';
const freddyTicketSummaryCard = '.freddy-summary-card';
const resolutionNoteCard = '.resolution-summary .resolution-summary-card';
const ticketSummaryButton = '.freddy-animation-summary-btn';
const ticketSummaryEditor= '.freddy-summary-card-details';
const froalaEditor = '.froala-editor-container .fr-element';
const feedbackButtons = '.fs-feedback-buttons';
const positiveFeedback = '[data-test-id="fs-feedback-upvote"]';
const negativeFeedback = '[data-test-id="fs-feedback-downvote"]';
const modalDownvote = '.ticket-freddy-si-summary-modal [data-test-id="fs-feedback-downvote"]';
const upvotedButton = '.upvoted';
const downvotedButton = '.downvoted';
const sideModalCrossButton = '.ticket-freddy-si-summary-modal [data-test-id="ember-modal-close"]';
const addAsParentTooltipWrapper = '.similar-tickets-actions .tooltip-wrapper';

export default create({
	similarTicketsList: collection(similarTicketItem, { select: clickable(this) }),
	isTicketSummaryModalVisible: isVisible(ticketSummaryModal),
	isTicketSummaryVisible: isVisible(freddyTicketSummaryCard),
	isResolutionNoteVisible: isVisible(resolutionNoteCard),
	isFeedbackButtonVisible: isVisible(feedbackButtons),
	clickUpvoteButton:	clickable(positiveFeedback),
	clickDownvoteButton: clickable(negativeFeedback),
	isVisibleUpvoteButton:	isVisible(positiveFeedback),
	isVisibleDownvoteButton: isVisible(negativeFeedback),
	isVisibleUpvotedButton: isVisible(upvotedButton),
	isVisibleDownvotedButton: isVisible(downvotedButton),
	modalDownvoteFeedbackButton: clickable(modalDownvote),
	sideModalCloseButton: clickable(sideModalCrossButton),
	clickGenerateTicketSummaryButton: clickable(ticketSummaryButton),
	isTicketSummaryEditorVisible: isVisible(ticketSummaryEditor),
	froalaEditorText: text(froalaEditor),
	isAddToChildActionDisabled: property('disabled', '[data-test-id="add_as_child"]'),
	isAddAsParentActionDisabled: property('disabled', '[data-test-id="add_as_parent_ticket"]'),
	addAsParentTooltipWrapper: {
		scope: addAsParentTooltipWrapper,
		hover: triggerable('mouseenter')
	},
	addAsParentTooltipContent: {
		isDescriptor: true,
		get() {
			const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
			return tooltipElement ? tooltipElement.textContent.trim() : '';
		}
	},
	isDownvotedTicketVisible: isVisible('.ct-12')
});
