import htmlEscape from 'freshservice/utils/html-escape';
import { module, test } from 'qunit';

module('Unit | Utility | html-escape', function() {
  test('Should escape html content', function(assert) {
    let result = htmlEscape('<img src=x onerror=alert(document.cookie)>');
    assert.equal(result, '&lt;img src&#x3D;x onerror&#x3D;alert(document.cookie)&gt;');
  });
});
