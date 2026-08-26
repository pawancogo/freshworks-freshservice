import htmlSanitize from 'freshservice/utils/html-sanitize';
import { module, test } from 'qunit';

module('Unit | Utility | html-sanitize', function() {
  test('Should sanitize all html content', function(assert) {
    let result = htmlSanitize('<b>hello</b>', { noTags: true });
    assert.equal(result, 'hello');
  });

  test('Should sanitize html content', function(assert) {
    let result = htmlSanitize('<img src=x onerror=alert(1)/>');
    assert.equal(result, '<img src="x">');
  });
});
