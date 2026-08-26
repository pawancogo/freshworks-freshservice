import { create, isVisible, text } from 'ember-cli-page-object';

export default create({
	empName: text('[data-test-id="cf_employee_name"] .eof-field-value'),
	empEmail: text("[data-test-id='cf_employee_email'] .eof-field-value"),
	multiSelectFieldValue: text("[data-test-id='msf_multi'] .eof-field-value"),
	emptyAttachField: text("[data-test-id='cf_attach'] .eof-field-value"),
	urlField: text("[data-test-id='cf_url'] .eof-field-value"),
	withAttachField: isVisible("[data-test-id='cf_attch_field'] .desc-attachment-list"),
});
