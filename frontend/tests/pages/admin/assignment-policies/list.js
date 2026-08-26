import {
	create,
	collection,
	clickable,
	text,
	isVisible,
	property
} from 'ember-cli-page-object';

export default create({
	title: text('.title'),
	createButton: {
		scope: '.btn-primary',
		text: text(),
		click: clickable(),
	},
	policyCards: collection('.policy-card', {
		name: text('.policy-name'),
		description: text('.description'),
		toggle: clickable('.policy-active-toggle input'),
		delete: clickable('[data-test-id="delete-policy-button"]'),
		isActive: property('checked', '.policy-active-toggle input'),
		disabledToggle: {
			scope: '.disabled-toggle-switch',
			click: clickable('input'),
			isDisabled: property('disabled', 'input')
		},
	}),
	pagination: {
		goToPage: clickable('[data-test-id="pageNavNext"]'),
	},
	loadingSpinner: isVisible('[data-test-loading-spinner]'),
	deleteModal: {
		isVisible: isVisible('.delete-policy-modal'),
		confirm: clickable('.btn-danger'),
		close: clickable('[data-test-id="modal-cancel"]'),
	},
	clickReorderBtn: clickable('.reorder-btn'),
	submitReorder: clickable('.reorder-page-section .btn-primary'),
	firstDragItem: '.reorder-list .dragSortItem:nth-child(1)'
});
