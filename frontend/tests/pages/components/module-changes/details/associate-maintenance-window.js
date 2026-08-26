import { is } from 'ember-cli-page-object';

export default {
    associateMaintenanceWindow: {
        scope: '.associate-maintenance-window',
        modalTitle: {
            scope: '[data-test-id="modal-title"]'
        },
        newMaintenanceWindowBtn: {
            scope: '[data-test-id="new-maintenance-window"]'
        },
        alertInfo: {
            scope: '[data-test-id="fs-alert-id"]',
            content: {
                scope: '.content'
            }
        },
        searchBar: {
            scope: '[data-test-field-name="searchTerm"]'
        },
        cancelButton: {
            scope: '[data-test-id="modal-cancel"]'
        },
        associateButton: {
            scope: '[data-test-id="modal-submit"]',
            isDisabled: is(':disabled'),
        },
        emptyStateAddBtn: {
            scope: '[data-test-id="new-maintenance-window-link"]'
        },
        emptyStateMessage: {
            scope: '.associate-maintenance-window-empty-state .empty-message'
        }
    }
};
