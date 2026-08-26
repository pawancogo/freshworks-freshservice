import { module, test } from 'qunit';
import textDirectionEditor from 'freshservice/utils/text-direction-editor';

module('Unit | Utility | text-direction-editor', function() {
  test('it correctly identifies text direction as RTL', function(assert) {
    let rtlText = 'مرحبا بالعالم'; // RTL text
    let direction = textDirectionEditor(rtlText);
    assert.equal(direction, 'rtl', 'RTL text direction identified correctly');
  });

  test('it correctly identifies text direction as LTR', function(assert) {
    let ltrText = 'Hello world'; // LTR text
    let direction = textDirectionEditor(ltrText);
    assert.equal(direction, 'ltr', 'LTR text direction identified correctly');
  });

  test('it correctly identifies text direction as RTL with mixed text', function(assert) {
    let mixedText = 'مرحبا Hello'; // Mixed text
    let direction = textDirectionEditor(mixedText);
    assert.equal(direction, 'rtl', 'RTL text direction identified correctly');
  });

  test('it correctly identifies text direction as LTR with mixed text', function(assert) {
    let mixedText = 'Hello مرحبا'; // Mixed text
    let direction = textDirectionEditor(mixedText);
    assert.equal(direction, 'ltr', 'LTR text direction identified correctly');
  });

  test('it correctly identifies text direction as LTR with only punctuation', function(assert) {
    let punctuationText = '!@#$%^&*()'; // Only punctuation
    let direction = textDirectionEditor(punctuationText);
    assert.equal(direction, 'ltr', 'LTR text direction identified correctly');
  });

  test('it correctly identifies text direction as LTR with empty string', function(assert) {
    let emptyText = ''; // Empty string
    let direction = textDirectionEditor(emptyText);
    assert.equal(direction, 'ltr', 'LTR text direction identified correctly for empty string');
  });
});
