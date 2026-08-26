import { module, test } from 'qunit';
import { AnchorTagOpenInNewPage } from 'freshservice/helpers/anchor-new-page';
import { htmlSafe } from '@ember/template';

module('Unit | Helper | anchor-tag-open-in-new-page', function() {

  test('should adds target="_blank" to anchor tags', function(assert) {
    const inputHtml = '<a href="https://example.com">Example Link</a>';
    const result = AnchorTagOpenInNewPage([inputHtml]);

    assert.ok(result.includes('target="_blank"'), 'Anchor tag should have target="_blank"');
		assert.ok(result.includes('rel="noopener noreferrer"'), 'Adds rel="noopener noreferrer" for security');
		
  });

  test('should not modify non-anchor tags', function(assert) {
    const inputHtml = '<div>Dummy text 1</div><span>Dummy text 2</span>';
    const result = AnchorTagOpenInNewPage([inputHtml]);

    assert.ok(result.includes('<div>Dummy text 1</div>'), 'Div content should remain unchanged');
    assert.ok(result.includes('<span>Dummy text 2</span>'), 'Span content should remain unchanged');
  });

  test('should leave existing target="_blank" attribute intact', function(assert) {
    const inputHtml = '<a href="https://example.com" target="_blank">Already open in new tab</a>';
    const result = AnchorTagOpenInNewPage([inputHtml]);

    assert.ok(result.includes('target="_blank"'), 'Anchor tag should retain target="_blank"');
  });

  test('should sanitizes malicious content - XSS', function(assert) {
    const inputHtml = '<a href="https://example.com">Click me</a><script>alert("XSS")</script>';
    const result = AnchorTagOpenInNewPage([inputHtml]);

    assert.notOk(result.includes('<script>'), 'Script tags should be removed to prevent XSS');
    assert.ok(result.includes('Click me'), 'Anchor text should still be present');
  });

	test('should sanitizes inline script content', function(assert) {
    const inputHtml = '<a onclick=\'(function() { console.error("error"); throw new Error("inline script") })()\' href="https://example.com">Click me</a><script>alert("XSS")</script>';
    const result = AnchorTagOpenInNewPage([inputHtml]);
		console.log('result', result);
    assert.notOk(result.includes('<script>'), 'Script tags should be removed to prevent XSS');
    assert.ok(result.includes('Click me'), 'Anchor text should still be present');
  });


  test('should handles empty input gracefully', function(assert) {
    const inputHtml = '';
    const result = AnchorTagOpenInNewPage([inputHtml]);

    assert.equal(result, '', 'Empty input should return an empty string');
  });

  test('should works with HTML-safe input', function(assert) {
    const inputHtml = htmlSafe('<a href="https://example.com">HTML Safe Link</a>');
    const result = AnchorTagOpenInNewPage([inputHtml]);

    assert.ok(result.includes('target="_blank"'));
  });

	test('Should Sanitizes malicious script in href attributes', function (assert) {
    const htmlString = `<a href="javascript:alert('XSS')">Click me</a>`;
    const sanitizedHtml = AnchorTagOpenInNewPage([htmlString]);

    assert.notOk(
      sanitizedHtml.includes('javascript:'),
      'Script in href should be sanitized'
    );
    assert.notOk(
      sanitizedHtml.includes('alert'),
      'Alert script should not exist in the output'
    );
  });

  test('Should sanitizes malformed HTML', function (assert) {
    const htmlString = `<a href="#" <script>alert('XSS')</script>>Click me</a>`;
    const sanitizedHtml = AnchorTagOpenInNewPage([htmlString]);

    // Assert that malformed HTML is sanitized
    assert.notOk(
      sanitizedHtml.includes('<script>'),
      'Malformed HTML should not allow scripts'
    );
  });


});
