import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {TRANSLATE_DELIMITER, stripNbsp, joinFreddyTranslationsOutput, splitFreddyTranslatedString } from 'freshservice/utils/freddy-translate';
module('Unit | Utility | freddy-translate', function(hooks) {
  setupTest(hooks);

  

  test('should stripNbsp clean up nbsp', function(assert) {
    assert.expect(3);
    assert.equal(stripNbsp('Hello&nbsp;World&nbsp;'), 'HelloWorld', 'should remove &nbsp; and trim whitespace');
    assert.equal(stripNbsp('&nbsp;&nbsp;'), '', 'should return empty string if only &nbsp; present');
    assert.equal(stripNbsp(null), '', 'should return empty string for null');
  });

  test('should joinFreddyTranslationsOutput return a joined string array', function(assert) {
    assert.expect(5);
    const result = joinFreddyTranslationsOutput(['Hello&nbsp;', '&nbsp;World', 'Test&nbsp;123']);
    const stingWithDelimeter = `Hello${TRANSLATE_DELIMITER}World${TRANSLATE_DELIMITER}Test123`
    const expected = [stingWithDelimeter];
    assert.deepEqual(result, expected, 'should join strings using TRANSLATE_DELIMITER');

    const resultWithEmpty = joinFreddyTranslationsOutput(['&nbsp;']);
    assert.deepEqual(resultWithEmpty, [""], 'should handle empty or nbsp-only strings');

    const resultInvalid = joinFreddyTranslationsOutput(null);
    assert.deepEqual(resultInvalid, [''], 'should return [\'\'] for non-array input');

    const resultEmptyArray = joinFreddyTranslationsOutput([]);
    assert.deepEqual(resultEmptyArray, [''], 'should return [\'\'] for empty array');

    const resultCustomDelimiter = joinFreddyTranslationsOutput(['a', 'b&nbsp;', 'c']);
    const expectedJoined = ['a' + TRANSLATE_DELIMITER + 'b' + TRANSLATE_DELIMITER + 'c'];
    assert.deepEqual(resultCustomDelimiter, expectedJoined, 'should use safe delimiter');
  });

  test('should splitFreddyTranslatedString split the Freddy\'s translated string and return array of string', function(assert) {
    assert.expect(2);
    const result = splitFreddyTranslatedString(`Hello${TRANSLATE_DELIMITER}World${TRANSLATE_DELIMITER}Test123`);
    const expected = ['Hello', 'World', 'Test123']
    assert.deepEqual(result, expected, 'should split strings using TRANSLATE_DELIMITER');
    const resultWithEmptyArray = splitFreddyTranslatedString([]);
    assert.deepEqual(resultWithEmptyArray, [], 'should return empty strings if the rawText is not a string');
  });
})
