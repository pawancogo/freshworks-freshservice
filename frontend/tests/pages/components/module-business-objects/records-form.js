import { create, isVisible, clickable, collection, fillable, blurrable, hasClass } from 'ember-cli-page-object';

export default create({
	scope: '.bo-records-form-dialog',
	isTitleVisible: isVisible('#modal-title'),
	getField: (name) => create({ scope: `[data-test-id="${name}"]` }),
	fieldsList: collection('[data-test-id="bo-records-field"]', {
		isErrorVisible: isVisible('[data-test-id="bo-records-error"]')
	}),
	clickSubmit: clickable('[data-test-id="record-submit-btn"]'),
	fillNumberValue: fillable('[data-test-id="Numbers Field"]'),

	numberField: {
		scope: '[data-test-id="Numbers Field"]',
		fillValue: fillable(),
		focusOut: blurrable(),
		hasError: hasClass('error')
	}
})
