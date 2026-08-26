import { getTranslationKeyForOperator } from 'freshservice/utils/modules/workspaces/migrate-utils';

import { module, test } from 'qunit';

module('Unit | Utility | modules/workspaces/migrate-utils', function() {

  test('Validating translation key for operators', function (assert) {
    assert.expect(3);
    assert.strictEqual(getTranslationKeyForOperator('is_in_the_range'), 'fs.common.between', 'Correct key for is_in_the_range');
    assert.strictEqual(getTranslationKeyForOperator('is_greater_than'), 'fs.common.between', 'Correct key for is_greater_than');
    assert.strictEqual(getTranslationKeyForOperator('is_in'), 'fs.oncall_schedule.ep.show.condition.operators.includes', 'is_in');
  });

  test('it returns correct key for default case', function (assert) {
    assert.expect(1);
    let operator = 'test';
    assert.strictEqual(getTranslationKeyForOperator(operator), `fs.oncall_schedule.ep.show.condition.operators.${operator}`, 'Correct key for default case');
  });
});
