import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";

module('Unit | Validator | custom-array-length-validator', function(hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let validator;

	hooks.beforeEach(function() {
		validator = this.owner.lookup('validator:custom-array-length-validator');
	});

	test('it returns true when value is within min total length', function(assert) {
		const mockModel = {
			get(attributeName) {
				return this[attributeName];
			},
			testArr: [1, 2, 3],
		};
		const options = { minLength: 2 };
		const result = validator.validate([], options, mockModel, 'testArr');

		assert.true(result, 'Returns true when value is within min total length');
	});

	test('it returns error message when value is below min total length', function(assert) {

		const mockModel = {
			get(attributeName) {
				return this[attributeName];
			},
			testArr: [1],
		};
		const options = { minLength: 2 };
		const result = validator.validate([], options, mockModel, 'testArr');

		assert.true(result.includes('fs.validation.custom_array_length_validation.min_total_length'), 'Returns error message when value is below min total length');
	});

	test('it returns true when value is within max total length', function(assert) {
		const mockModel = {
			get(attributeName) {
				return this[attributeName];
			},
			testArr: [1, 2, 3],
		};
		const options = { maxLength: 4, minLength: 2 };
		const result = validator.validate([], options, mockModel, 'testArr');

		assert.true(result, 'Returns true when value is within max total length');
	});

});

