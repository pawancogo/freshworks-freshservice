import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { t } from 'ember-intl/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Validator | no-html', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	let validator;

	hooks.beforeEach(function () {
		validator = this.owner.lookup('validator:no-html');
	});

	test('it returns true for an empty value', function (assert) {
		const value = '';
		const result = validator.validate(value);

		assert.true(result, 'Returns true for an empty value');
	});

	test('it returns true for a valid name', function (assert) {
		const value = 'abc';
		const result = validator.validate(value);

		assert.true(result, 'Returns true for a valid input');
	});

	test('it returns an error message for an input having encoded tag', function (assert) {
		const value = "%3Cscript%3Ealert('XSS')%3C/script%3E";
		const options = {};
		const result = validator.validate(value, options);

		assert.equal(
			result,
			t('fs.validation.no_html'),
			'Returns an error message on encoded html input'
		);
	});
	
	test('it returns an error message for an input having HTML tag', function (assert) {
		const value = "<div><p>Unclosed Tag";
		const options = {};
		const result = validator.validate(value, options);

		assert.equal(
			result,
			t('fs.validation.no_html'),
			'Returns an error message on HTML tag input'
		);
	});
});
