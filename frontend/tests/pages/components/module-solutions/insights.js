import { create, isVisible, text, fillable, collection, clickable } from 'ember-cli-page-object';

const SELECTORS = {
	ASSIGN_AGENT_TITLE: '.title',
	SUBTEXT: '.resolve-cue-sub-title',
	FILL_DESCRIPTION: '.froala-editor-container .fr-element',
	WORKSPACE_SELECTION: '[data-test-id="workspace-selection"]',
	GROUP_SELECTION: '[data-test-id="group-selection"]',
	AGENT_SELECTION: '[data-test-id="agent-selection"]',
	ASSIGN_BTN: '[data-test-id="assign-btn"]',
	SOLUTION_ARTICLE: '[data-test-id="cue-solution-article"]',
	SOLUTION_ARTICLE_INPUT: '[data-test-id="cue-solution-article-input"]',
	ARTICLE_LIST: '.article-list',
	SECTION_KEYWORD: '.section-keyword',
	ARTICLE_TITLE: '.article-title',
	ADD_KEYWORDS: '.add-keywords',
	RESOLVE_CUE_WARNING_BTN: '[data-test-id="resolve-cue-warning-close-btn"]',
	MODAL_CLOSE_BTN: '[data-test-id="ember-modal-close"]',
	EMPTY_STATE_VISIBLE: '.empty-state-for-articles',
	RESOLVE_CUE_WARNING: '.resolve-cue-warning-title',
	RESOLVE_CUE_MODAL: '.resolve-cue-modal'
};

export default create({
	assignAgentTitle: text(SELECTORS.ASSIGN_AGENT_TITLE),
	subtext: text(SELECTORS.SUBTEXT),
	fillDescription: fillable(SELECTORS.FILL_DESCRIPTION),
	assign_agent: {
		workspaceSelection: {
			scope: SELECTORS.WORKSPACE_SELECTION,
			exists: isVisible(),
			list: collection('.ember-power-select-options > li'),
			selectedItemWsName: text('.ember-power-select-selected-item .ws-name'),
		},
		groupSelection: {
			scope: SELECTORS.GROUP_SELECTION,
			exists: isVisible(),
			list: collection('.ember-power-select-options > li'),
			selectedItem: text('.ember-power-select-selected-item'),
		},
		agentSelection: {
			scope: SELECTORS.AGENT_SELECTION,
			exists: isVisible(),
			list: collection('.ember-power-select-options > li'),
			selectedItem: text('.ember-power-select-selected-item'),
		}
	},
	assignBtn: {
		scope: SELECTORS.ASSIGN_BTN,
		click: clickable()
	},
	solution_article: {
		article: {
			scope: SELECTORS.SOLUTION_ARTICLE,
			exists: isVisible(),
		},
		articleInput: {
			scope: SELECTORS.SOLUTION_ARTICLE_INPUT,
			exists: isVisible(),
		},
		articleList: {
			scope: SELECTORS.ARTICLE_LIST,
			exists: isVisible()
		},
		sectionKeyword: collection(SELECTORS.SECTION_KEYWORD),
		articleTitle: collection(SELECTORS.ARTICLE_TITLE),
		addKeywords: {
			scope: SELECTORS.ADD_KEYWORDS,
			click: clickable()
		},
		resolveCueWarningBtn: {
			scope: SELECTORS.RESOLVE_CUE_WARNING_BTN,
			exists: isVisible(),
			click: clickable()
		},
		modalCloseBtn: {
			scope: SELECTORS.MODAL_CLOSE_BTN,
			click: clickable()
		},
		emptyStateVisible: isVisible(SELECTORS.EMPTY_STATE_VISIBLE),
		assignBtn: {
			scope: SELECTORS.ASSIGN_BTN
		},
		resolveCueWarning: {
			scope: SELECTORS.RESOLVE_CUE_WARNING,
			exists: isVisible()
		},
		resolveCueModal: {
			scope: SELECTORS.RESOLVE_CUE_MODAL,
			exists: isVisible()
		}
	}
});