import {
	create,
	collection,
	count,
	triggerable
} from 'ember-cli-page-object';

export default create({
	pagination: {
		top: {
			scope: '.right-section .ember-pagination',
			label: {
				scope: '[data-test-id="pagination-details"]'
			},
			next: {
				scope: '[data-test-id="pageNavNext"]'
			},
			previous: {
				scope: '[data-test-id="pageNavPrev"]'
			}
		},
		bottom: {
			scope: ''
		}
	},
	filter: {
		toggle: {
			scope: 'button#view-query-form-trigger'
		},
		pane: {
			scope: '[data-test-id="view-query-form-section"]',
			search: {
				scope: '.module-view-query-form-search input'
			},
			fields: collection('[data-test-field-name="filter-service-form"] [formserv-field-name]'),
			buttons: {
				submit: {
					scope: '.form-button--submit'
				}
			},
			reset: {
				scope: '#view-query-form-reset'
			},
			accessibleArea: {
				scope: '.view-query-form-indicator-bottom'
			}
		}
	},
	settings: {
		scope: '.column-customizer',
		toggle: {
			scope: '.settings-new-icon'
		},
		density: {
			default: { scope: '[data-test-id="view-table"]' },
			compact: { scope: '[data-test-id="view-compact"]' }
		},
		customFieldDate: {
			scope: '[data-test-id="for-header-8"]'
		},
		customFieldBoolean: {
			scope: '[data-test-id="for-header-15"]'
		},
		customFieldCount: {
			scope: '[data-test-id="for-header-11"]'
		},
		buttons: {
			scope: '.column-customizer-footer-buttons',
			update: {
				scope: '[data-test-id="update"]'
			},
			cancel: {
				scope: '[data-test-id="cancel"]'
			}
		}
	},
	search: {
		scope: '.search-input-wrapper',
		input: {
			scope: '.service-list-search-input',
			enter: triggerable('keyup', '', { eventProperties: { keyCode: 13, key: 'Enter' } })
		},
		clear: {
			scope: '.search-clear'
		}
	},
	notifications: {
		autoRefresh: {
			scope: '[data-test-id="refresh-notification"]'
		}
	},
	create: {
		reset: {
			scope: '.trash-filter-btn'
		},
		empty: {
			scope: '.empty-actions button[data-test-id="create"]'
		},
		button: {
			scope: '#right-section-actions button[data-test-id="create"]'
		},
		modifySearch: {
			scope: '#service_clear_search_keywords'
		},
		resetFilter: {
			scope: '#service_reset_filter'
		}
	},
	table: {
		scope: '.services-table-wrapper',
		options: {
			selectAll: {
				scope: '.select-all-btn #ui-component-check-box-input'
			},
			alerts: {
				ams: {
					scope: '.enable-alert-banner',
					content: {
						scope: '.content'
					},
					close: {
						scope: 'button[data-test-id="fs-alert-close"]'
					}
				}
			},
			buttons: {
				restore: {
					scope: '[data-test-id="restore"]'
				},
				deleteForever: {
					scope: '[data-test-id="delete-forever"]'
				}
			}
		},
		header: {
			scope: 'table thead tr.et-tr th',
			items: collection('')
		},
		rows: collection('table tbody tr.et-tr', {
			data: collection('td', {
				checkbox: {
					scope: '[data-test-id="checkbox-cell"] input[type="checkbox"]'
				},
			}),
			statusCell: collection('.cell_default_status_item .health-status-trigger', {
				option: {
					scope: '[data-test-id="status-cell"]'
				}
			}),
			statusSelectDropdown: collection('.ember-basic-dropdown-content ul[role="menu"] li')
		}),
		checkboxCount: count('[data-test-id="checkbox-cell"] input[type="checkbox"]')
	}
});

export const headerPageTitleContainer = create({
	scope: '#header-page-title-container',
	viewPane: {
		burgerMenu: {
			scope: '.burger-menu-container button.menu-trigger'
		},
		items: collection('.service-view-list li')
	},
})

export const serviceCreateModal = create({
	scope: '.service-create-modal',
	form: {
		scope: '[data-test-field-name="create-service-form"]',
		name: {
			scope: '[name="service[name]"]'
		},
		health: {
			scope: '[data-test-field-name="typeFields.health_1"] .ember-basic-dropdown'
		},
		type: {
			scope: '[data-test-field-name="create-service-form"] [data-test-field-name="assetTypeId"] .ember-basic-dropdown'
		},
		workspace: {
			scope: '[formserv-field-name="workspaceId"] .ember-basic-dropdown'
		},
	},
	attachment: {
		scope: '[data-test-id="service-form-attached-files"]',
		file: {
			scope: 'a.file span'
		},
		remove: {
			scope: 'button.delete-file'
		}
	},
	buttons: {
		scope: '.ember-modal-footer',
		save: {
			scope: 'button[data-test-id="new-service-save-btn"]'
		},
		cancel: {
			scope: 'button[data-test-id="modal-cancel"]'
		}
	}
});

const modalButtons = {
	buttons: {
		confirm: {
			scope: 'button[data-test-id="modal-submit"]'
		},
		cancel: {
			scope: 'button[data-test-id="modal-cancel"]'
		}
	}
};

export const deleteConfirmModal = create({
	scope: '.ember-modal-dialog.ember-modal-confirm',
	...modalButtons
});

export const enableServiceTypeModal = create({
	scope: '.enableServiceType',
	...modalButtons
});
