import { create, isVisible, text } from 'ember-cli-page-object';

export default create({
	rmName: text('[data-test-id="actor_2"] .eod-field-value'),
	empName: text("[data-test-id='cf_employee_name'] .eod-field-value"),
	multiSelectFieldValue: text("[data-test-id='msf_multi_srp'] .eod-field-value"),
	emptyAttachField: text("[data-test-id='cf_attach'] .eod-field-value"),
	urlField: text("[data-test-id='cf_url'] .eod-field-value"),
	withAttachField: isVisible("[data-test-id='cf_attch_field'] .desc-attachment-list"),
});
