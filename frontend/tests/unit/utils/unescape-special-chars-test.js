import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import { module, test } from 'qunit';

module('Unit | Utility | unescape-special-chars', function() {
  test('Should unescape special characters', function(assert) {
    let result = unEscapeSpecialChars('&lt;img src=&quot;&#39;x&apos;s&#39;&quot; onerror=alert(document.cookie)&gt;');
    assert.equal(result, '<img src="\'x\'s\'" onerror=alert(document.cookie)>');
  });

  test('Should return empty string if input is empty', function(assert) {
    let result = unEscapeSpecialChars('');
    assert.equal(result, '');
  });

  test('Should return null if input is null', function(assert) {
    let result = unEscapeSpecialChars(null);
    assert.equal(result, null);
  });
});