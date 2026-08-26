import { clickable, create, isPresent, hasClass, notHasClass, collection, fillable, text, property } from 'ember-cli-page-object';

const clientDetailsContainer = '.client-details-container';
const emberTableWrapper = '.ember-table-wrapper';
const editClientBtn = '[data-test-id="edit-client"]';
const pageNextBtn = '.client-details-container #top-pagination-next';
const nameColumnHeader = '[data-name="name"]';
const sendEmailButton = '[data-test-id="send-activation-email-btn"]';
const tableBody = 'table tbody';
const contactDetails = '.contact-details';
const accordianHeader = '.accordion-header';
const addContactModal = '.client-contact-add-modal';
const editContactModal = '[data-test-id="edit-contact"]';
const primaryEmailField = '[data-test-field-name="primaryEmail"]';
const newEmailField = '[data-test-field-name="newEmail"]';
const firstNameField = '[data-test-field-name="firstName"]';
const lastNameField = '[data-test-field-name="lastName"]';
const backgroundInformationField = '[data-test-field-name="description"]';
const workPhoneField = '[data-test-field-name="phone"]';
const mobilePhoneField = '[data-test-field-name="mobile"]';
const canSeeTicketsField = '[data-test-field-name="departmentHead"] input';
const clearDepartmentBtn = '[formserv-field-name="departmentId"] button.ember-power-select-clear-btn';
const canSeeChangesField = '[data-test-field-name="changeDepartmentHead"] input';
const canSeeTicketForClientField = '[data-test-field-name="ticketWorkspaceHead"] input';
const saveButton = '.ember-modal-footer .btn-primary';
const validEmailButton = '[data-test-id="validate-email-btn"]';
const confirmEmailButton = '[data-test-id="confirm-email-btn"]';
const changeEmailButton = '.change-email';
const addEmailButton = '[data-test-id="add-email-btn"]';
const removeEmailButton = '[data-test-id="remove-email-btn"]';
const closeModalButton = '[data-test-id="close-modal"]';
const duplicateEmailErrorBanner = '.change-email-error-message';
const confirmEmailWarningBanner = '.change-email-warning-message';
const addContactModalButton = '[data-test-id="add-contact-btn"]';
const changeClientButton = '[data-test-id="changeClient-contact"]';
const tabsItem = '.associated-tabs-list .tabs__item';
const convertToAgentButton = '.covert-to-agent-action-btn';
const convertToFullTimeAgentButton = '.full-time-action-btn';
const convertToOccasionalAgentButton = '.occasional-agent-action-btn';
const closeContactMergeModalButton = '[data-test-id="close-contact-merge-modal"]';
const contactMergeActionButton = '.merge-action-btn';
const contactMergeReviewButton = '.confirm-merge-btn';
const contactMergeSearchInput = '.contact-select-wrapper .ember-power-select-search-input';
const contactMergeSearchClearButton = '.contact-merge-clear-btn';
const mergeContactBtn = '[data-test-id="merge-contact"]';
const mergeContactModal = '.merge-contact-modal';
const footerModal = '.merge-contact-modal .ember-modal-footer';
const moreOptionsButton = '.more-options-wrapper .btn-icon';
const deactivateContactButton = '[data-test-id="deactivate-contact"]';
const reactivateContactButton = '[data-test-id="reactivate-contact"]';
const deactivateConfirmModal = '.contact-deactivate-confirmation-modal';
const pagination = '.ember-pagination';
const contactFilterDropdown = '[data-test-id="contacts-filters"]';
const backToContactsButton = '[data-test-id="back-to-list"]';
const exportButton = '.table-export-btn';
const contactFilterEmptyState = '[data-test-id="no-filter-results"]';
const contactFilterEmptyMessage = '.empty-state-msg';
const changeClientModal = ".change-client";
const optOutOption = '[data-test-id="opt_out_analytics-contact"]';
const forgetUserOption = '[data-test-id="forget_user-contact"]';
const forgetUserModal = '.forget-user-confirm-modal';
const optOutConfirmModal = '.opt-out-confirm-modal';
const addTagsContainer = '.add-tags-container';
const unblockContactWarning = '.blocked-contact-inline-message';
const unblockContactWarningMessage = '.blocked-contact-inline-message .alert-content';
const unblockContactBtn = '.blocked-contact-inline-message .unblock-btn';

export default create({
    editClientBtn: clickable(editClientBtn),
    clientDetailsContainerPresent: isPresent(clientDetailsContainer),
    emberTableWrapperPresent: isPresent(emberTableWrapper),
    sendEmailButtonPresent: isPresent(sendEmailButton),
    clickSendEmailButton: clickable(sendEmailButton),
    clickNextPage: clickable(pageNextBtn),
    clickNameColumnHeader: clickable(nameColumnHeader),
    contactDetailsPesent: isPresent(contactDetails),
    accordianHeaderPresent: isPresent(accordianHeader),
    clickAccordianHeader: clickable(accordianHeader),
    sendEmailButton: {
        scope: sendEmailButton,
        text: text('.email-status-text'),
    },
    tabButtons: collection(tabsItem, {
        isActive: hasClass('active', this),
        click: clickable(this)
    }),
    emberTable: {
        scope: '.ember-table-wrapper',
        tableRows: collection(`${tableBody} tr`, {
            isHighlighted: hasClass('highlight-marker', this),
            isNotHighlighted: notHasClass('highlight-marker', this),
            checkboxSelection: {
                scope: '[data-test-id="checkbox-cell"] input',
                click: clickable(),
                isDisabled: property('disabled')
            }
        }),
        tableOptions: {
            scope: '.table-options',
            pagination: {
                scope: pagination,
                isPresent: isPresent(this)
            },
            deactivateBtn: {
                scope: '[data-test-id="deactivate-contacts"]',
                click: clickable()
            },
            reactivateBtn: {
                scope: '[data-test-id="reactivate-contacts"]',
                click: clickable()
            },
            sendEmail: {
                scope: '[data-test-id="sendActivationEmail-contacts"]',
                click: clickable()
            },
            unblockBtn: {
                scope: '[data-test-id="unblock-contacts"]',
                click: clickable()
            },
        }
    },
    addContactModalPresent: isPresent(addContactModal),
    fillInPrimaryEmail: fillable('input', { scope: primaryEmailField } ),
    fillInNewEmail: fillable('input', { scope: newEmailField } ),
    fillInFirstName: fillable('input', { scope: firstNameField }),
    fillInLastName: fillable('input', { scope: lastNameField }),
    fillInBackgroundInformation: fillable('textarea', { scope: backgroundInformationField } ),
    fillInWorkPhone: fillable('input', { scope: workPhoneField } ),
    fillInMobilePhone: fillable('input', { scope: mobilePhoneField } ),
    clickCanSeeTickets: clickable(canSeeTicketsField),
    canSeeTicketsDisabled: property('disabled', canSeeTicketsField),
    clearDeapartment: clickable(clearDepartmentBtn),
    clickCanSeeChanges: clickable(canSeeChangesField),
    clickCanSeeTicketForClient: clickable(canSeeTicketForClientField),
    clickSaveButton: clickable(saveButton),
    validEmailButtonPresent: isPresent(validEmailButton),
    confirmEmailButtonPresent: isPresent(confirmEmailButton),
    changeEmailButtonPresent: isPresent(changeEmailButton),
    clickValidatEmailButton: clickable(validEmailButton),
    clickConfirmEmailButton: clickable(confirmEmailButton),
    clickChangeEmailButton: clickable(changeEmailButton),
    secondaryEmailFields: collection('.email-list .email-item', {
        fillText: fillable('input'),
        clickRemoveEmailButton: clickable(removeEmailButton),
    }),
    clickAddEmailButton: clickable(addEmailButton),
    clickCloseModalButton: clickable(closeModalButton),
    duplicateEmailErrorBannerPresent: isPresent(duplicateEmailErrorBanner),
    confirmEmailWarningBannerPresent: isPresent(confirmEmailWarningBanner),
    clickAddContactModalButton: clickable(addContactModalButton),
    clickEditContactButton: clickable(editContactModal),
    firstNameFieldHasError: hasClass('form-field--has-errors', firstNameField),
    convertToAgentButtonPresent: isPresent(convertToAgentButton),
    clickConvertToAgentButton: clickable(convertToAgentButton),
    convertToFullTimeAgentButtonPresent: isPresent(convertToFullTimeAgentButton),
    convertToOccasionalAgentButtonPresent: isPresent(convertToOccasionalAgentButton),
    clickConvertToFullTimeAgentButton: clickable(convertToFullTimeAgentButton),
    clickConvertToOccasionalAgentButton: clickable(convertToOccasionalAgentButton),
    clickCloseContactMergeModalButton: clickable(closeContactMergeModalButton),
    clickContactMergeActionButton: clickable(contactMergeActionButton),
    clickContactMergeReviewButton: clickable(contactMergeReviewButton),
    fillContactMergeSearchInput: fillable(contactMergeSearchInput),
    clickOutside: clickable(footerModal),
    clickClearContactMergeSearchInput: clickable(contactMergeSearchClearButton),
    mergeContactBtnPresent: isPresent(mergeContactBtn),
    clickMergeContactBtn: clickable(mergeContactBtn),
    mergeContactModalPresent: isPresent(mergeContactModal),
    selectedContactCards: collection('.contact-merge-selection-container .contact-card', {
        name: text('.avatar-contact-name'),
        removeButtonExists: isPresent('.remove-contact-btn'),
        clickRemoveButton: clickable('.remove-contact-btn'),
    }),
    searchResultsContactCards: collection('.contact-select-wrapper .ember-power-select-options .contact-card', {
        name: text('.avatar-contact-name'),
        clickAddButton: clickable('.add-contact-btn')
    }),
    reviewSecondaryContactCards: collection('.secondary-contacts-container .contact-card', {
        name: text('.avatar-contact-name')
    }),
    reviewPrimaryContactCard: {
        scope: '.contact-merge-confirmation-container .contact-card:first-child',
        name: text('.avatar-contact-name'),
    },
    moreOptionsPresent: isPresent(moreOptionsButton),
    clickMoreOptions: clickable(moreOptionsButton),
    deactivateBtnPresent: isPresent(deactivateContactButton),
    clickDeactivateBtn: clickable(deactivateContactButton),
    reactivateBtnPresent: isPresent(reactivateContactButton),
    clickReactivateBtn: clickable(reactivateContactButton),
    changeClientBtnPresent: isPresent(changeClientButton),
    clickChangeClientBtn: clickable(changeClientButton),
    changeClientModalPresent: isPresent(changeClientModal),
    changeClientErrorBannerPresent: isPresent('.inline-error-message'),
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
    changeClientModal: {
        scope: changeClientModal,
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
    verifyEmailBanner: {
		scope: '.ember-alert-warning',
        isPresent: isPresent(this),
        clickVerfiyEmail: clickable('a')
	},
    optOutConfirmModal: {
        scope: optOutConfirmModal,
        isPresent: isPresent(this),
        submitButton: {
            scope: '[data-test-id="modal-submit"]',
            click: clickable()
        },
        cancelButton: {
            scope: '[data-test-id="modal-cancel"]',
            click: clickable()
        }
    },
    forgetUserModal: {
        scope: forgetUserModal,
        isPresent: isPresent(this),
        submitButton: {
            scope: '[data-test-id="modal-submit"]',
            click: clickable()
        },
        cancelButton: {
            scope: '[data-test-id="modal-cancel"]',
            click: clickable()
        }
    },
    addTagsContainer: {
        scope: addTagsContainer,
        isPresent: isPresent(this),
        tagsContainer: {
            scope: '.tags-container',
            isPresent: isPresent(this),
            tags: collection('.tags', {
                removeTag: clickable('.btn-icon'),
            }),
            addButton: {
                scope: '.btn-icon-text',
                click: clickable()
            }
        },
        errorText: text('.form-field--errors'),
        saveButton: {
            scope: '.btn-primary',
            click: clickable(),
            isDisabled: property('disabled')
        },
        cancelButton: {
            scope: '.btn-secondary',
            click: clickable()
        }
    },
    contactsFilterDropdown: {
        scope: contactFilterDropdown,
        click: clickable('.btn-trigger'),
        dropdownOptions: {
            scope: '.ember-basic-dropdown-content',
            allContacts: {
                scope: '[data-test-id="all-option"]',
                click: clickable()
            },
						vipContacts: {
                scope: '[data-test-id="vip_user-option"]',
                click: clickable()
            },
            deactivatedContacts: {
                scope: '[data-test-id="deleted-option"]',
                click: clickable()
            },
            blockedContacts: {
                scope: '[data-test-id="blocked-option"]',
                click: clickable()
            },
            unverifiedContacts: {
                scope: '[data-test-id="unverified-option"]',
                click: clickable()
            }
        }
    },
    clickBackToContacts: clickable(backToContactsButton),
    exportButtonPresent: isPresent(exportButton),
    clickExportButton: clickable(exportButton),
    clickOptOutOption: clickable(optOutOption),
    clickForgetUserOption: clickable(forgetUserOption),
    contactFilterEmptyStatePresent: isPresent(contactFilterEmptyState),
		contactFilterEmptyStateMessage: text(contactFilterEmptyMessage),
    isUnblockWarningPresent: isPresent(unblockContactWarning),
    unblockContactWarningMessage: text(unblockContactWarningMessage),
    clickUnblockContactBtn: clickable(unblockContactBtn),
})