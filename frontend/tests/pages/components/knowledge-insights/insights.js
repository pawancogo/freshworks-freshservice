// tests/pages/knowledge-insights.js
import { create, clickable, text, isVisible, attribute } from 'ember-cli-page-object';

const SELECTORS = {
	DROPDOWN: '[data-test-id="dropdown-container"]',
	DROPDOWN_TRIGGER: '[data-test-id="dropdown-trigger"]',
	DROPDOWN_ASSIGNED_ITEM: '[data-test-id="dropdown-item-assigned"]',
	DROPDOWN_UNASSIGNED_ITEM: '[data-test-id="dropdown-item-unassigned"]',
	DROPDOWN_HELP_TEXT: '[data-test-id="dropdown-helptext"]',
	SELECTED_VIEW: '[data-test-id="selected-view"]',
	CUE_LINK: '.cue-link',
	ASSIGN_TO_AGENT: '.assign-to-agent',
	ASSIGN_TO_AGENT_BTN: '[data-test-id="assign-btn"]',
	CUE_DETAILS_MODAL: '[data-test-id="cue-details-modal"]',
	CUE_DETAILS_MODAL_CLOSE: '[data-test-id="ember-modal-close"]',
	CUE_DETAILS_MODAL_TITLE: '[data-test-id="selected-cue-text"]',
	CUE_HELPFUL_MODAL: '[data-test-id="cue-helpful-modal"]',
	CUE_UPVOTE: '[data-test-id="cue-upvote"]',
	CUE_HELPFUL_MODAL_SUBMIT: '[data-test-id="modal-submit"]',
	CUE_ASSIGN_TO_AGENT_MODAL: '.resolve-cue-modal',
	CREATE_AND_VIEW_INSIGHT_BTN: '.article-insight-btn',
	EMPTY_STATE: '.empty-states .empty-state-messages',
};

export default create({
	dropdown: {
		scope: SELECTORS.DROPDOWN,
		trigger: {
			scope: SELECTORS.DROPDOWN_TRIGGER,
			click: clickable(),
		},
		assignedItem: {
			scope: SELECTORS.DROPDOWN_ASSIGNED_ITEM,
			click: clickable(),
		},
		unassignedItem: {
			scope: SELECTORS.DROPDOWN_UNASSIGNED_ITEM,
			click: clickable(),
		},
		helpText: {
			scope: SELECTORS.DROPDOWN_HELP_TEXT,
			isVisible: isVisible(),
			text: text(),
		},
	},
	selectedView: {
		scope: SELECTORS.SELECTED_VIEW,
		text: text(),
		isVisible: isVisible()
	},
	table: {
		cueLink: {
			scope: SELECTORS.CUE_LINK,
			click: clickable(),
		},
		assignToAgentBtn: {
			scope: SELECTORS.ASSIGN_TO_AGENT,
			click: clickable(),
		}
	},
	cueDetailsModal: {
		scope: SELECTORS.CUE_DETAILS_MODAL,
		isVisible: isVisible(),
	},
	cueDetailTitle: {
		scope: SELECTORS.CUE_DETAILS_MODAL_TITLE,
		text: text(),
	},
	upvote: {
		scope: SELECTORS.CUE_UPVOTE,
		isVisible: isVisible(),
		click: clickable(),
	},
	modalClose: {
		scope: SELECTORS.CUE_DETAILS_MODAL_CLOSE,
		click: clickable(),
	},
	cueHelpfulModal: {
		scope: SELECTORS.CUE_HELPFUL_MODAL,
		isVisible: isVisible(),
	},
	submitFeedback: {
		scope: SELECTORS.CUE_HELPFUL_MODAL_SUBMIT,
		click: clickable(),
	},
	assignToAgentModal: {
		scope: SELECTORS.CUE_ASSIGN_TO_AGENT_MODAL,
		isVisible: isVisible(),
		assignToAgentBtn: {
			scope: SELECTORS.ASSIGN_TO_AGENT_BTN,
			click: clickable(),
		},
		createAndViewInsightBtn: {
			scope: SELECTORS.CREATE_AND_VIEW_INSIGHT_BTN,
			attribute: attribute('contenteditable')
		}
	},
	emptyState: {
		scope: SELECTORS.EMPTY_STATE,
		isVisible: isVisible(),
		message: {
			scope: '.empty-message',
			text: text(),
		}
	}
});
