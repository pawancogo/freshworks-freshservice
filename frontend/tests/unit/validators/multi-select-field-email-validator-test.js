import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Validator | multi-select-field-email-validator', function(hooks) {
	setupTest(hooks);

	let options = {
		message: 'invalid fields',
		attributeName: 'emailField'
	};
	let validator;

	hooks.beforeEach(function () {
		validator = this.owner.lookup('validator:multi-select-field-email-validator');
	});

	test('Should not break even if options attribute is not passed.', function(assert) {
		let model = {
			emailField: [{details: "andrea@freshservice.com"}]
		};
		let message = validator.validate(model.emailField, '', model, 'emailField');
		assert.equal(message, true);
	});

	test('Should return true on valid value', function(assert) {
		let model = {
			emailField: [{details: "andrea@freshservice.com"}]
		};
		let message = validator.validate(model.emailField, options, model);
		assert.equal(message, true);
	});

	test('Should return error message on invalid value', function(assert) {
		let model = {
			emailField: [{details: "andrea@freshservice"}]
		};
		let message = validator.validate(model.emailField, options, model);
		assert.equal(message, options.message);
	});

});
