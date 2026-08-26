import { clickable, create, text, isPresent, fillable, collection } from 'ember-cli-page-object';

const formBaseClass = '.edit-client-modal';
const editClientBtn = '[data-test-id="edit-client"]';
const nextClientBtn = '[data-test-id="item-next-btn"]';
const editClientFormTitle = `${formBaseClass} #modal-title`;
const moreOptionsTrigger = '.bulk-more-trigger';
const deleteClientOption = '[data-test-id="delete-client"]';
const deactivateClientOption = '[data-test-id="deactivate-client"]';
const reactivateClientOption = '[data-test-id="reactivate-client"]';
const deactivateConfirmModal = '.deactivate-client-confirm-modal';
const deleteConfirmModal = '.delete-confirm-modal';
const clientNameField = '[data-test-field-name="clientName"]';
const dedicatedDefaultPortalError = '.dedicated-default-portal-error-message';
const detailPageTabsContainer = '.client-details-tabs';
const detailPageTabs = `${detailPageTabsContainer} .multitab-navitem`;

function addClickEvent(selector) {
    return {
        scope: selector,
        click: clickable(this),
        isPresent: isPresent(this),
    };
}

export default create({
    editClientBtn: clickable(editClientBtn),
    nextClientBtnExists: isPresent(nextClientBtn),
    clickNextClientBtn: clickable(nextClientBtn),
    editClientFormTitle: text(editClientFormTitle),
    moreOptionsTrigger: addClickEvent(moreOptionsTrigger),
    deleteClientOption: addClickEvent(deleteClientOption),
    deactivateClientOption: addClickEvent(deactivateClientOption),
    reactivateClientOption: addClickEvent(reactivateClientOption),
    fillInClientName: fillable('input', { scope: clientNameField }),
    dedicatedDefaultPortalErrorPresent: isPresent(dedicatedDefaultPortalError),
    deactivationConfirmModal: {
        scope: deactivateConfirmModal,
        isPresent: isPresent(this),
        submitButton: {
            scope: '[data-test-id="modal-submit"]',
            click: clickable()
        },
        cancelButton: {
            scope: '[data-test-id="modal-cancel"]',
            click: clickable()
        },
    },
    deleteConfirmModal: {
        scope: deleteConfirmModal,
        isPresent: isPresent(this),
        submitButton: {
            scope: '[data-test-id="modal-submit"]',
            click: clickable()
        },
        cancelButton: {
            scope: '[data-test-id="modal-cancel"]',
            click: clickable()
        },
    },
    clientDescriptionExists: isPresent('#client_description_wrapper'),
    locationCard: {
        scope: '.location-card',
        isPresent: isPresent(this),
        primaryLocationName: text('.primary-value-link'),
    },
    contactCard: {
        scope: '.contacts-card',
        isPresent: isPresent(this),
        primaryContactName: text('.primary-value-link'),
    },
    supportPortalCard: {
        scope: '.support-portal-card',
        isPresent: isPresent(this),
    },
    domainCard: {
        scope: '.domain-card',
        isPresent: isPresent(this),
    },
    additionalInfoCard: {
        scope: '.additional-info-card',
        isPresent: isPresent(this),
        container: {
            scope: '#card-field-parent-container',
            items: collection('.card-field-container', {
                title: text('.card-field-label'),
                value: text('[data-test-id="client-field-value"]'),
            }),
        },
    },
    detailPageTabs: collection(detailPageTabs, {
        click: clickable(),
    }),
})
