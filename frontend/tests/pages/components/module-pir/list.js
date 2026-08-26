import { create, count, collection, is, property } from 'ember-cli-page-object';

export default create({
	header: {
		scope: '.pir-list-breadcrumbs .title',
	},
	content: {
		scope: '.post-incident-reports-table-wrapper',
		table: {
			scope: '.ember-table-wrapper',
			totalRows: count('tbody tr'),
			totalColumns: count('thead th'),
			body: {
				scope: 'tbody',
				rows: collection('tr'),
				firstRow: '.ember-table-wrapper tbody tr:nth-child(2)',
				ticketIdHoverCard: collection('tr .cell_default_ticket_id_item', {
					selector: '[data-test-id="card-on-hover-cell-wrapper"]',
					content: {
						scope: '.card-on-hover-cell-content.ember-tooltip-show',
						details: {
							scope: '.card-details',
						},
					},
				}),
				impactedServicesHoverCard: collection(
					'tr .cell_default_impacted_services_item',
					{
						selector: '.services-link-dropdown .ember-basic-dropdown-trigger',
						content: {
							scope: '.impacted-services-card-content',
						},
					}
				),
			},
			sortBy: {
				scope: '[data-test-id="table-sort-default-dropdown"]',
				trigger: {
					scope: '.ember-basic-dropdown-trigger',
				},
				sortOptions: collection('.sort-option'),
			},
			pagination: {
				scope: '.pagination-wrapper',
				nextBtn: {
					scope: '[data-test-id="next-btn"]',
					isDisabled: is(':disabled'),
				},
				prevBtn: {
					scope: '[data-test-id="previous-btn"]',
					isDisabled: is(':disabled'),
				},
			},
			columnCustomiser: {
				scope: '.pir-column-customizer',
				columnCustomiserModal: {
					scope: '[data-test-id="column-customizer-btn"]',
				},
				headers: collection('.module-table-header', {
					checkbox: {
						scope: 'input[type="checkbox"]',
						checked: property('checked'),
					},
					label: {
						scope: 'label',
					},
				}),
				footer: {
					scope: '.column-customizer-footer-buttons',
					updateBtn: {
						scope: '[data-test-id="update"]',
					},
					cancelBtn: {
						scope: '[data-test-id="cancel"]',
					},
				},
			},
      tableOptions: {
        scope: '.table-options',
        newPirBtn: {
          scope: '.new-pir-btn'
        }
      }
		},
	},
	sidebar: {
		scope: '.pir-filter-sidebar'
	},
	filterToggle: {
		scope: '#view-query-form-trigger',
	}
});


