import { clickable, create, fillable, isPresent, text, attribute } from 'ember-cli-page-object';
import { buildDataTestSelector } from 'freshservice/tests/pages/components/utils/other-utils';

const formTitle = '[data-test-id="new-clients-form-title"]';
export const clientFieldsPrefix = '.new-entity-form-elements-container > .ember-form > form > .client-fields-container';
const locationFieldsPrefix = '#client-location';
const domainsPrefix = '.email-domain-fields-container';
const primaryContactFieldsPrefix = '.primary-contacts-fields-container';
const clientImageField = '.upload-image-section';
const clientNameInput = buildDataTestSelector(clientFieldsPrefix, 'name', 'input');
const clientNameError = buildDataTestSelector(clientFieldsPrefix, 'name', '.form-field--errors');
const clientStateError = buildDataTestSelector(clientFieldsPrefix, 'state', '.form-field--errors');
const supportPortalPlaceholder = buildDataTestSelector(domainsPrefix, 'portal', '.ember-power-select-placeholder');
const supportPortalTrigger = buildDataTestSelector(domainsPrefix, 'portal', '.ember-power-select-trigger');
const supportPortalValue = buildDataTestSelector(domainsPrefix, 'portal', '.selected-option-wrap');
const supportPortalClear = buildDataTestSelector(domainsPrefix, 'portal', '.ember-power-select-clear-btn');
const emailDomainField = buildDataTestSelector(domainsPrefix, 'domain', 'input');
const supportPortalMessage = '.map-support-portal-message .alert-content';
const testParag = buildDataTestSelector(clientFieldsPrefix, 'customFields.testparag', 'textarea');
const testParagError = buildDataTestSelector(clientFieldsPrefix, 'customFields.testparag', '.form-field--errors');
const primaryContactFirstName = buildDataTestSelector(primaryContactFieldsPrefix, 'pCFirstName', 'input');
const primaryContactFirstNameError = buildDataTestSelector(primaryContactFieldsPrefix, 'pCFirstName', '.form-field--errors');
const emailDomainError = buildDataTestSelector(domainsPrefix, 'domain', '.form-field--errors');
const primaryContactLastName = buildDataTestSelector(primaryContactFieldsPrefix, 'pCLastName', 'input');
const primaryContactLastNameError = buildDataTestSelector(primaryContactFieldsPrefix, 'pCLastName', '.form-field--errors');
const primaryContactEmail = buildDataTestSelector(primaryContactFieldsPrefix, 'pCEmail', 'input');
const primaryContactEmailError = buildDataTestSelector(primaryContactFieldsPrefix, 'pCEmail', '.form-field--errors');
const locationName = buildDataTestSelector(locationFieldsPrefix, 'name', 'input');
const locationNameError = buildDataTestSelector(locationFieldsPrefix, 'name', '.form-field--errors');
const createClientBtn = '[data-test-id="new-client-form-submit"]';
const cancelClientBtn = '[data-test-id="new-client-cancel"]';
const urlField = buildDataTestSelector(clientFieldsPrefix, 'customFields.url', 'input');
const decimalField = buildDataTestSelector(clientFieldsPrefix, 'customFields.decimal', 'input');

export default create({
    formTitle: text(formTitle),
    fillClientName: fillable(clientNameInput),
    isClientNameDisabled: attribute('disabled', clientNameInput),
    isEmailDomainDisabled: attribute('disabled', emailDomainField),
    clientName_error: text(clientNameError),
    clientName_hasError: isPresent(clientNameError),
    clientState_hasError: isPresent(clientStateError),
    supportPortalText: text(supportPortalValue),
    supportPortalPlaceholder: text(supportPortalPlaceholder),
    supportPortalTriggerDisabled: attribute('aria-disabled', supportPortalTrigger),
    supportPortalMessageText: text(supportPortalMessage),
    clickSupportPortalClear: clickable(supportPortalClear),
    isSupportPortalClearPresent: isPresent(supportPortalClear),
    fillPrimaryContactFirstName: fillable(primaryContactFirstName),
    primaryContactFirstName_hasError: isPresent(primaryContactFirstNameError),
    emailDomain_hasError: isPresent(emailDomainError),
    fillPrimaryContactLastName: fillable(primaryContactLastName),
    primaryContactLastName_hasError: isPresent(primaryContactLastNameError),
    fillPrimaryContactEmail: fillable(primaryContactEmail),
    primaryContactEmail_error: text(primaryContactEmailError),
    primaryContactEmail_hasError: isPresent(primaryContactEmailError),
    fillLocationName: fillable(locationName),
    locationName_hasError: isPresent(locationNameError),
    isSubmitPresent: isPresent(createClientBtn),
    createClient: clickable(createClientBtn),
    isSubmitClientDisabled: attribute('disabled', createClientBtn),
    cancelClient: clickable(cancelClientBtn),
    fillTestParag: fillable(testParag),
    testParag_error: text(testParagError),
    clickOnImageField: clickable(clientImageField),
    fillUrlField: fillable(urlField),
    fillDecimalField: fillable(decimalField),
})