import { create, fillable, clickable, isVisible, isPresent, text, count, hasClass, attribute } from 'ember-cli-page-object';

export default create({
	header: {
		scope: '.insert-solution-header',
		title: text('.title'),
		newSolutionButton: {
			scope: '.new-solution-btn',
			text: text()
		}
	},
	search: {
		articles: fillable('.search-text-box'),
		searchBar: {
			scope: '[data-test-id="solution-search-bar"]',
			isPresent: isPresent()
		}
	},
	new: {
		save: clickable('.insert-solution-modal .btn-primary'),

		hasErrorTitle: isVisible('[data-test-field-name="title"] .form-field--errors'),
		hasErrorDescription: isVisible('[data-test-field-name="description"] .form-field--errors'),

		fillTitle: fillable('[data-test-field-name="title"] input'),
		fillDescription: fillable('.froala-editor-container .fr-element')
	},
	quickPreview: {
		toggleButton: '[data-test-id="quick-preview-btn"]',
		isToggleButtonPresent: isPresent('[data-test-id="quick-preview-btn"]'),
		isToggleButtonActive: hasClass('active', '[data-test-id="quick-preview-btn"]'),
		clickToggle: clickable('[data-test-id="quick-preview-btn"]'),
		isRightPanePresent: isPresent('.right-pane'),
		isRightPaneVisible: isVisible('.right-pane'),
		isModalExpanded: hasClass('modal-expanded', '.insert-solution-modal.quick-preview-modal'),
		toggleButtonIcon: attribute('data-icon', '[data-test-id="quick-preview-btn"] .svg-16'),
		toggleButtonAriaLabel: attribute('aria-label', '[data-test-id="quick-preview-btn"]')
	},
	solutions: {
		list: '.tkt-insert-suggestion-list li',
		listCount: count('.tkt-insert-suggestion-list li'),
		isListPresent: isPresent('.tkt-insert-suggestion-list li'),
		getCardByIndex: (index) => `.tkt-insert-suggestion-list li:nth-child(${index + 1})`,
		firstCard: '.tkt-insert-suggestion-list li:first-child',
		secondCard: '.tkt-insert-suggestion-list li:nth-child(2)',
		thirdCard: '.tkt-insert-suggestion-list li:nth-child(3)',
		activeCard: '.tkt-insert-suggestion-list li.active',
		isActiveCardPresent: isPresent('.tkt-insert-suggestion-list li.active'),
		isFirstCardActive: hasClass('active', '.tkt-insert-suggestion-list li:first-child'),
		isSecondCardActive: hasClass('active', '.tkt-insert-suggestion-list li:nth-child(2)'),
		isThirdCardActive: hasClass('active', '.tkt-insert-suggestion-list li:nth-child(3)'),
		clickCard: clickable('.tkt-insert-suggestion-list li:first-child'),
		clickCardByIndex: (index) => clickable(`.tkt-insert-suggestion-list li:nth-child(${index + 1})`),
		insertContentBtn: {
			scope: '[data-test-id="insert-content-btn"]',
			click: clickable()
		}
	},
	emptyState: {
		scope: '.empty-sidemodal-list-content',
		message: text('.empty-message'),
		isMessagePresent: isPresent('.empty-message')
	},
	modal: {
		hasQuickPreviewClass: hasClass('quick-preview-modal', '.ember-modal-dialog.insert-solution-modal'),
		hasExpandedClass: hasClass('modal-expanded', '.insert-solution-modal.quick-preview-modal')
	}
});
