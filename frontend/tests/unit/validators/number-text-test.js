import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Validator | number-text', function(hooks) {
	setupTest(hooks);

	let validator;

	hooks.beforeEach(function() {
		validator = this.owner.lookup('validator:number-text');
	});

	test('it returns true for an empty value when allowBlank is true', function(assert) {
		const value = '';
		const options = { allowBlank: true };
		const result = validator.validate(value, options);

		assert.true(result, 'Returns true for an empty value when allowBlank is true');
	});

	test('it returns true for a valid number', function(assert) {
		const value = '123';
		const result = validator.validate(value, {});

		assert.true(result, 'Returns true for a valid number');
	});

	test('it returns true for a valid negative number', function(assert) {
		const value = '-123';
		const result = validator.validate(value, {});

		assert.true(result, 'Returns true for a valid negative number');
	});

	test('it returns an error message for an invalid number', function(assert) {
		const value = 'invalid';
		const result = validator.validate(value, {});

		assert.strictEqual(result, 'This field is invalid', 'Returns an error message for an invalid number');
	});

	test('it returns an error message for a number exceeding 19 digits', function(assert) {
		const value = '12345678901234567890';
		const result = validator.validate(value, {});

		assert.strictEqual(result, 'This field is invalid', 'Returns an error message for a number exceeding 19 digits');
	});
});
