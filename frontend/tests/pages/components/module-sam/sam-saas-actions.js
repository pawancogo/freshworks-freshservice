import {
	create,
	value,
	clickable,
	isVisible
} from 'ember-cli-page-object';

import formFields from 'freshservice/tests/pages/components/utils/form-fields';

// actions
let submitBtn = '[data-test-id=modal-submit]';
let modalClose = '[data-test-id=ember-modal-close]';

let serviceItemCreateWrapper = '[data-test-id=service-item-create-wrapper]';
let takeAction = '[data-test-id=take-action-btn]';
let createServiceItem = '[data-test-id=create-service-item]';
let srFormSubmit = '[data-test-id=sr-form-submit]';
let inProgressCard = '[data-test-id=in-progress-card]';
let successCard = '[data-test-id=success-card]';
let failureCard = '[data-test-id=failure-card]';
let partialSuccessCard = '[data-test-id=partial-success-card]';
let srItemLink = '[data-test-id=sr-item-link]';
let resendSr = '[data-test-id=resend-sr]';


let serviceRequestForm = '[data-test-id=sr-form-container]'
let applicationName = '[data-test-field-name="customField.cf_application_name_1"] input';




// table props
let emptyTableState = '.lt-no-data';

export default create({

	// clicks
	takeAction: clickable(takeAction),
	confirmSubmit: clickable(submitBtn),
	closeModal: clickable(modalClose),
	openSr: clickable(srItemLink),
	resendSr: clickable(resendSr),
	submitSrForm: clickable(srFormSubmit),
	createServiceItem: clickable(createServiceItem),

		// get value
	applicationNameValue: value(applicationName),


	// visible
	isTableEmpty: isVisible(emptyTableState),
	isServiceItemCreateVisible: isVisible(serviceItemCreateWrapper),
	isServiceRequestFormVisible: isVisible(serviceRequestForm),
	isInProgressCardVisible: isVisible(inProgressCard),
	isSuccessCardVisible: isVisible(successCard),
	isFailureCardVisible: isVisible(failureCard),
	isPartialSuccessCardVisible: isVisible(partialSuccessCard),
	isSrItemLinkVisible: isVisible(srItemLink),
	isResendSrVisible: isVisible(resendSr),

	// form fields
	formUtils: formFields

});
