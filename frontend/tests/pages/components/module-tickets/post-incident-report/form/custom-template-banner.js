import { collection, create } from 'ember-cli-page-object';

export default create({
    templateBanner: {
        scope: '.custom-template-container',
        templatesSelect: {
            scope: '.templates-list',
            trigger: {
                scope: '.ember-power-select-trigger'
            },
            selectedItem: {
                scope: '.ember-power-select-selected-item'
            },
            list: {
                scope: '.ember-power-select-options',
                items: collection('.ember-power-select-option')   
            }
        }
    },
    confirmationModal: {
        scope: '.change-template-confirmation-modal',
        header: {
            scope: '.ember-modal-header',
            title: {
                scope: '.title'
            }
        },
        footer: {
            scope: '.ember-modal-footer',
            submit: {
                scope: '[data-test-id="modal-submit"]'
            },
            cancel: {
                scope: '[data-test-id="modal-cancel"]'
            }
        }
    }
});