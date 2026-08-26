import { module, test } from 'qunit';
import hashCode from 'freshservice/utils/hash-code';

module('Unit | Utility | hash-code', function() {
  test('it returns 0 for an empty string', function(assert) {
    let result = hashCode('');
    assert.strictEqual(result, 0, 'Empty string should return hash code 0');
  });

  test('it returns a valid hash code for a non-empty string', function(assert) {
    let result = hashCode('Hello, world!');
    assert.strictEqual(result, 1880044555, "'Hello, world!' should return hash code 1880044555");
  });
});
