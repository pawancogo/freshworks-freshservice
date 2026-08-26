import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Validator | date-time-validator', function(hooks) {
  setupTest(hooks);

  let validator;

	hooks.beforeEach(function() {
		validator = this.owner.lookup('validator:date-time-validator');
	});

	test('it returns true when visibleTillDateTime is present', function(assert) {
		const model = { visibleTill: true, visibleTillDateTime: '2024-04-25T12:00:00' };
		const result = validator.validate(null, null, model);
		assert.true(result, 'Returns true when visibleTillDateTime is present');
	});

	test('it returns error message when visibleTill is present but visibleTillDateTime is missing', function(assert) {
		const model = { visibleTill: true };
		const result = validator.validate(null, null, model);
		assert.true(result.includes('fs.dashboard.announcements.time_field_error'), 'Returns error message when visibleTill is present but visibleTillDateTime is missing');
	});

	test('it returns true when visibleTill is missing', function(assert) {
		const model = { visibleTill: false };
		const result = validator.validate(null, null, model);
		assert.true(result, 'Returns true when visibleTill is missing');
	});
});
