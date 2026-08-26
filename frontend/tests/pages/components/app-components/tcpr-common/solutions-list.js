import { create, clickable, isPresent, hasClass, text, collection, attribute, triggerable } from 'ember-cli-page-object';

const SELECTORS = {
	CARD_ITEM: '[data-test-id="solution-card-wrapper"]',
	SOLUTION_TITLE: '[data-test-id^="solution-title-"]',
	EXTERNAL_TAG: '[data-test-id^="external-tag-"]',
	DRAFT_TAG: '[data-test-id^="draft-tag-"]',
	WORKSPACE_FOLDER: '.workspace-folder',
	CATEGORY_NAME: '.folder-name',
	SEPARATOR: '.seperator',
	FOLDER_ICON: '.folder-icon',
	INSERT_URL_BTN: '[data-test-id="insert-url-btn"]',
	INSERT_CONTENT_BTN: '[data-test-id="insert-content-btn"]',
	TITLE_BUTTON: 'button.tkt-suggestion-card-title',
	TITLE_DIV: '.tkt-suggestion-card-title.solution-title.ellipsis:not(button)',
	LINK_ICON: '[data-test-id="insert-url-btn"] .svg-16',
	FILE_ICON: '[data-test-id="insert-content-btn"] .svg-16'
};

export default create({
	cards: collection(SELECTORS.CARD_ITEM, {
		clickCard: clickable(),
		triggerEnter: triggerable('keydown'),
		triggerSpace: triggerable('keydown'),
		role: attribute('role'),
		tabindex: attribute('tabindex'),
		hasActiveClass: hasClass('active'),
		cardClass: attribute('class'),
		title: {
			scope: SELECTORS.SOLUTION_TITLE,
			text: text('.solution-title')
		},
		titleButton: {
			scope: SELECTORS.TITLE_BUTTON,
			isPresent: isPresent(),
			click: clickable()
		},
		titleDiv: {
			scope: SELECTORS.TITLE_DIV,
			isPresent: isPresent()
		},
		externalTag: {
			scope: SELECTORS.EXTERNAL_TAG,
			isPresent: isPresent(),
			text: text()
		},
		draftTag: {
			scope: SELECTORS.DRAFT_TAG,
			isPresent: isPresent(),
			text: text()
		},
		workspaceFolder: {
			scope: SELECTORS.WORKSPACE_FOLDER,
			isPresent: isPresent(),
			text: text()
		},
		separator: {
			scope: SELECTORS.SEPARATOR,
			isPresent: isPresent(),
			text: text()
		},
		categoryName: {
			scope: SELECTORS.CATEGORY_NAME,
			text: text()
		},
		folderIcon: {
			scope: SELECTORS.FOLDER_ICON,
			isPresent: isPresent()
		},
		insertURLButton: {
			scope: SELECTORS.INSERT_URL_BTN,
			isPresent: isPresent(),
			click: clickable()
		},
		insertContentButton: {
			scope: SELECTORS.INSERT_CONTENT_BTN,
			isPresent: isPresent(),
			click: clickable()
		},
		linkIcon: {
			scope: SELECTORS.LINK_ICON,
			isPresent: isPresent()
		},
		fileIcon: {
			scope: SELECTORS.FILE_ICON,
			isPresent: isPresent()
		}
	})
});

