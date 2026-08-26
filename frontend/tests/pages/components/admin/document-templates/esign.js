import { create, clickable, isVisible } from 'ember-cli-page-object';

export default create({
	isEsignDropdownVisible: isVisible('[data-test-field-name="esignAppId"]'),
	esignProviderDropdownTrigger: clickable('[data-test-id="esign-provider-select-dropdown"] .ember-basic-dropdown-trigger'),
	selectCustomAppFirstOption: clickable('[data-test-id="esign-provider-select-dropdown"] [data-option-index="1"]'),
	esignDisabledErrorShown: isVisible('.esign-provider-error-alert')
});
