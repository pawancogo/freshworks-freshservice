import { collection, property, create, attribute } from 'ember-cli-page-object';
import { pageSideBar } from 'freshservice/tests/pages/components/app-components/side-bar';

export default create({
	pirTemplatesListPage: {
		scope: '.post-incident-report-templates',
		pageSubheader: {
			scope: '.page-subheader',
			title: {
				scope: '[data-test-id="header-title"]',
			},
			newTemplateBtn: {
				scope: '[data-test-id="new-template-btn"]',
			},
		},
		contentList: {
			scope: '.content-list',
			cardListItem: collection('.card-list-item', {
				toggle: {
					scope: '[data-test-id="toggle-state"]',
					input: {
						scope: 'input',
						checked: property('checked'),
					},
				},
				details: {
					scope: '.card-list-item-details',
					titleContainer: {
						scope: '.card-list-item-title-container',
						titleText: {
							scope: '.title-text',
						},
						primaryBadge: {
							scope: '[data-test-id="primary-badge"]',
						},
					},
					info: {
						scope: '.card-list-item-info',
						createdBy: {
							scope: '[data-test-id="created-by"]',
						},
					},
				},
				actions: {
					scope: '.card-list-item-actions',
					edit: {
						scope: '.edit-btn',
						href: attribute('href'),
					},
					actionsDropdown: {
						scope: '.actions-dropdown',
						trigger: {
							scope: '.ember-basic-dropdown-trigger',
						},
						delete: {
							scope: '[data-test-btn="delete-action"]',
						},
						export: {
							scope: '[data-test-btn="export-action"]',
						},
						clone: {
							scope: '[data-test-id="clone-action"]',
							href: attribute('href'),
						},
						markAsPrimary: {
							scope: '[data-test-btn="mark-as-primary-action"]',
						},
					},
				},
			}),
		},
		sideBar: {
			...pageSideBar,
		},
	},
	deleteConfirmationModal: {
		scope: '.pir-template-delete-confirmation-modal',
		cancelBtn: {
			scope: '[data-test-id="modal-cancel"]',
		},
		deleteBtn: {
			scope: '[data-test-id="modal-submit"]',
		},
	},
});
