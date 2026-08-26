import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, settled, triggerKeyEvent, triggerEvent, blur } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import sinon from 'sinon';

import TEXTAREA_PO from 'freshservice/tests/pages/components/admin/document-templates/textarea-with-placeholders';

module('Integration | Component | admin/document-templates/textarea-with-placeholders', function(hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function() {
	this.allA = [
	  { label: 'Employee Name', value: '{{employee.name}}' },
	  { label: 'Employee Address', value: '{{employee.address}}' },
	  { label: 'Current Date', value: '{{current.date}}' },
	];
	this.configA = { employee: () => {}, current: () => {} };

	this.allB = [
	  { label: 'Manager Name', value: '{{manager.name}}' },
	  { label: 'Manager Email', value: '{{manager.email}}' },
	];
	this.configB = { manager: {} };

	set(this, 'allPlaceholders', this.allA);
	set(this, 'placeholdersConfig', this.configA);
	set(this, 'searchPlaceholdersLimit', undefined);
	set(this, 'disabled', false);
	set(this, 'required', false);
	set(this, 'prefix', null);
	set(this, 'errorMessage', null);
	set(this, 'value', '');
	set(this, 'onChange', () => {});
	set(this, 'onBlur', () => {});
  });

  async function renderComponent() {
	await render(hbs`
	 <Admin::DocumentTemplates::TextareaWithPlaceholders
	   @placeholdersConfig={{this.placeholdersConfig}}
	   @allPlaceholders={{this.allPlaceholders}}
	   @searchPlaceholdersLimit={{this.searchPlaceholdersLimit}}
	   @disabled={{this.disabled}}
	   @required={{this.required}}
	   @prefix={{this.prefix}}
	   @errorMessage={{this.errorMessage}}
	   @value={{this.value}}
	   @onChange={{this.onChange}}
	   @onBlur={{this.onBlur}}
	 />
	`);
  }

  async function openDropdown(searchText = '{{e') {
	await TEXTAREA_PO.typeInTextarea(searchText);
	await waitFor('.placeholder-textarea-dropdown', { timeout: 1500 });
  }

  test('renders label, required star, and default hint', async function(assert) {
	assert.expect(3);
	set(this, 'required', true);
	await renderComponent();
	assert.ok(TEXTAREA_PO.isVisible, 'Component visible');
	assert.ok(TEXTAREA_PO.labelText.includes('*'), 'Required star shown');
	assert.ok(TEXTAREA_PO.hintText.length > 0, 'Default hint shown');
  });

  test('shows error state and message when errorMessage is passed', async function(assert) {
	assert.expect(2);
	set(this, 'errorMessage', 'Some error');
	await renderComponent();
	assert.ok(TEXTAREA_PO.isErrorVisible, 'Error hint visible');
	assert.equal(TEXTAREA_PO.hintText, 'Some error', 'Error message rendered');
  });

  test('placeholders availability toggles dropdown behavior with @allPlaceholders', async function(assert) {
	assert.expect(2);
	await renderComponent();
	await openDropdown();
	assert.ok(TEXTAREA_PO.isDropdownVisible, 'Dropdown visible when placeholders are available');
	set(this, 'allPlaceholders', []);
	await settled();
	// Close any previously open dropdown explicitly since filtering won't rerun when list is empty
	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'Escape');
	await TEXTAREA_PO.typeInTextarea('');
	await TEXTAREA_PO.typeInTextarea('{{e');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown hidden when no placeholders');
  });

  test('typing "{{" opens dropdown and filters (respects debounce and limit)', async function(assert) {
	assert.expect(3);
	set(this, 'searchPlaceholdersLimit', 1);
	await renderComponent();
	await openDropdown('{{emp');
	assert.ok(TEXTAREA_PO.isDropdownVisible, 'Dropdown visible');
	assert.equal(TEXTAREA_PO.options.length, 1, 'Respects search limit');
	assert.ok(TEXTAREA_PO.options.objectAt(0).text.includes('emp'), 'Highlighted match present');
  });

  test('keyboard navigation and selection with Enter/Tab (no newline)', async function(assert) {
	assert.expect(5);
	const onChange = sinon.spy((v) => set(this, 'value', v));
	set(this, 'onChange', onChange);
	await renderComponent();
	await openDropdown('{{emp');

	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'ArrowDown');
	assert.equal(TEXTAREA_PO.activeOptionText, TEXTAREA_PO.options.objectAt(1).text, 'Second option becomes active');

	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'Enter');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown closed after Enter');
	assert.ok(onChange.called, 'onChange called');
	assert.equal(this.value, '{{employee.address}}', 'Value inserted at cursor');

	await openDropdown('{{emp');
	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'Tab');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown closed after Tab');
  });

  test('Escape closes dropdown without changing value', async function(assert) {
	assert.expect(2);
	set(this, 'value', 'prefix');
	await renderComponent();
	await TEXTAREA_PO.typeInTextarea('prefix{{emp');
	await waitFor('.placeholder-textarea-dropdown', { timeout: 1500 });
	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'Escape');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown closed');
	assert.equal(TEXTAREA_PO.textareaValue, 'prefix{{emp', 'Value unchanged');
  });

  test('click to insert an option updates value and closes dropdown', async function(assert) {
	assert.expect(3);
	const onChange = sinon.spy((v) => set(this, 'value', v));
	set(this, 'onChange', onChange);
	await renderComponent();
	await openDropdown('{{curr');
	await TEXTAREA_PO.options.objectAt(0).click();
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown closed');
	assert.ok(onChange.called, 'onChange called');
	assert.true(this.value.includes('{{current'), 'Selected value inserted');
  });

  test('focusout triggers onBlur and closes dropdown', async function(assert) {
	assert.expect(2);
	const onBlur = sinon.spy();
	set(this, 'onBlur', onBlur);
	await renderComponent();
	await openDropdown();
	await blur('#placeholder-textarea');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown closed on blur');
	assert.ok(onBlur.calledOnce, 'onBlur called');
  });

  test('prefix: empty prefix does not apply styles', async function(assert) {
	assert.expect(2);
	set(this, 'prefix', null);
	await renderComponent();
	
	const textarea = document.querySelector('#placeholder-textarea');
	assert.notOk(textarea.style.textIndent, 'No textIndent without prefix');
	assert.notOk(textarea.style.paddingTop?.includes('calc'), 'No custom padding without prefix');
  });

  test('prefix: LTR text applies styles correctly', async function(assert) {
	assert.expect(3);
	set(this, 'prefix', 'https://example.com/base');
	await renderComponent();
	
	assert.ok(TEXTAREA_PO.isPrefixVisible, 'Prefix visible');
	const textarea = document.querySelector('#placeholder-textarea');
	assert.notEqual(textarea.style.textIndent, '', 'textIndent applied');
	assert.notEqual(textarea.style.paddingTop, '', 'paddingTop applied');
  });

  test('prefix: RTL direction triggers visual line grouping logic', async function(assert) {
	assert.expect(3);
	set(this, 'prefix', 'RTL prefix text');

	// Mock getComputedStyle to return RTL direction
	const originalGetComputedStyle = window.getComputedStyle;
	sinon.stub(window, 'getComputedStyle').callsFake((el) => {
	  const result = originalGetComputedStyle(el);
	  if (el.classList?.contains('placeholder-textarea-prefix')) {
		return { ...result, direction: 'rtl' };
	  }
	  return result;
	});

	// Mock Range.prototype.getClientRects to return multiple rects on different lines
	const mockRects = [
	  { top: 0, left: 100, width: 50, height: 20 },
	  { top: 0, left: 50, width: 40, height: 20 },
	  { top: 20, left: 100, width: 60, height: 20 },
	];
	const originalCreateRange = document.createRange;
	sinon.stub(document, 'createRange').callsFake(() => {
	  const range = originalCreateRange.call(document);
	  sinon.stub(range, 'getClientRects').returns(mockRects);
	  return range;
	});

	await renderComponent();

	assert.ok(TEXTAREA_PO.isPrefixVisible, 'Prefix visible');
	const textarea = document.querySelector('#placeholder-textarea');
	assert.ok(textarea.style.paddingTop.includes('calc'), 'paddingTop calculated for wrapped RTL lines');
	assert.ok(textarea.style.textIndent, 'textIndent applied based on last visual line width');

	// Restore stubs
	window.getComputedStyle.restore();
	document.createRange.restore();
  });

  test('prefix: RTL with single rect per line groups correctly', async function(assert) {
	assert.expect(2);
	set(this, 'prefix', 'Single line RTL');

	const originalGetComputedStyle = window.getComputedStyle;
	sinon.stub(window, 'getComputedStyle').callsFake((el) => {
	  const result = originalGetComputedStyle(el);
	  if (el.classList?.contains('placeholder-textarea-prefix')) {
		return { ...result, direction: 'rtl' };
	  }
	  return result;
	});

	// Single rect (single visual line)
	const mockRects = [
	  { top: 0, left: 0, width: 100, height: 20 },
	];
	const originalCreateRange = document.createRange;
	sinon.stub(document, 'createRange').callsFake(() => {
	  const range = originalCreateRange.call(document);
	  sinon.stub(range, 'getClientRects').returns(mockRects);
	  return range;
	});

	await renderComponent();

	const textarea = document.querySelector('#placeholder-textarea');
	assert.ok(textarea.style.paddingTop, 'paddingTop applied for single RTL line');
	assert.equal(textarea.style.textIndent, '100px', 'textIndent equals single rect width');

	window.getComputedStyle.restore();
	document.createRange.restore();
  });

  test('prefix: RTL with multiple rects on same line sums widths correctly', async function(assert) {
	assert.expect(2);
	set(this, 'prefix', 'Multi-segment RTL');

	const originalGetComputedStyle = window.getComputedStyle;
	sinon.stub(window, 'getComputedStyle').callsFake((el) => {
	  const result = originalGetComputedStyle(el);
	  if (el.classList?.contains('placeholder-textarea-prefix')) {
		return { ...result, direction: 'rtl' };
	  }
	  return result;
	});

	// Multiple rects on same top position (same visual line, BiDi segments)
	const mockRects = [
	  { top: 0, left: 100, width: 30, height: 20 },
	  { top: 0, left: 50, width: 40, height: 20 },
	  { top: 0, left: 0, width: 25, height: 20 },
	];
	const originalCreateRange = document.createRange;
	sinon.stub(document, 'createRange').callsFake(() => {
	  const range = originalCreateRange.call(document);
	  sinon.stub(range, 'getClientRects').returns(mockRects);
	  return range;
	});

	await renderComponent();

	const textarea = document.querySelector('#placeholder-textarea');
	assert.ok(textarea.style.paddingTop, 'paddingTop applied');
	// All rects on same line, total width = 30 + 40 + 25 = 95
	assert.equal(textarea.style.textIndent, '95px', 'textIndent sums all segment widths on last line');

	window.getComputedStyle.restore();
	document.createRange.restore();
  });

  test('prefix: RTL with wrapped lines calculates extra padding', async function(assert) {
	assert.expect(2);
	set(this, 'prefix', 'Wrapped RTL prefix');

	const originalGetComputedStyle = window.getComputedStyle;
	sinon.stub(window, 'getComputedStyle').callsFake((el) => {
	  const result = originalGetComputedStyle(el);
	  if (el.classList?.contains('placeholder-textarea-prefix')) {
		return { ...result, direction: 'rtl' };
	  }
	  return result;
	});

	// Three visual lines (top: 0, 20, 40)
	const mockRects = [
	  { top: 0, left: 0, width: 100, height: 20 },
	  { top: 20, left: 0, width: 100, height: 20 },
	  { top: 40, left: 0, width: 50, height: 20 },
	];
	const originalCreateRange = document.createRange;
	sinon.stub(document, 'createRange').callsFake(() => {
	  const range = originalCreateRange.call(document);
	  sinon.stub(range, 'getClientRects').returns(mockRects);
	  return range;
	});

	await renderComponent();

	const textarea = document.querySelector('#placeholder-textarea');
	// 3 visual lines => extraLines = 2, paddingTop includes 2 * 20 = 40px extra
	assert.ok(textarea.style.paddingTop.includes('40px'), 'paddingTop includes extra lines calculation');
	assert.equal(textarea.style.textIndent, '50px', 'textIndent equals last line width');

	window.getComputedStyle.restore();
	document.createRange.restore();
  });

  test('active tab context: updating placeholders and config updates results and modules', async function(assert) {
	assert.expect(3);
	await renderComponent();
	await TEXTAREA_PO.typeInTextarea('{{man');
	await settled();
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'No manager placeholders initially');

	set(this, 'allPlaceholders', this.allB);
	set(this, 'placeholdersConfig', this.configB);
	await settled();

	await openDropdown('{{man');
	assert.ok(TEXTAREA_PO.isDropdownVisible, 'Dropdown visible after tab switch args update');
	assert.ok(TEXTAREA_PO.options.objectAt(0).text.toLowerCase().includes('manager'), 'Dropdown shows manager placeholders');
  });

  test('ArrowUp wraps to last option when first is active', async function(assert) {
	assert.expect(2);
	await renderComponent();
	await openDropdown();
	// Initially first option (index 0) is active; ArrowUp should wrap to last
	const lastIndex = TEXTAREA_PO.options.length - 1;
	const lastText = TEXTAREA_PO.options.objectAt(lastIndex).text;
	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'ArrowUp');
	assert.equal(TEXTAREA_PO.activeOptionText, lastText, 'ArrowUp wraps to last option');
	// ArrowUp again should move to previous (last-1)
	const prevText = TEXTAREA_PO.options.objectAt(lastIndex - 1).text;
	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'ArrowUp');
	assert.equal(TEXTAREA_PO.activeOptionText, prevText, 'ArrowUp moves to previous option');
  });

  test('syncScroll translates prefix opposite to textarea scrollTop', async function(assert) {
	assert.expect(2);
	set(this, 'prefix', 'https://example.com/very/long/prefix/that/wraps');
	// Ensure textarea has scrollable content
	set(this, 'value', Array.from({ length: 100 }).map((_, i) => `line ${i}`).join('\n'));
	await renderComponent();
	const textarea = document.querySelector('#placeholder-textarea');
	const prefix = document.querySelector('.placeholder-textarea-prefix');
	// Simulate a vertical scroll and dispatch scroll event
	textarea.scrollTop = 25;
	await triggerEvent('#placeholder-textarea', 'scroll');
	assert.ok(prefix, 'Prefix element present');
	assert.equal(prefix.style.transform, 'translateY(-25px)', 'Prefix translated to -scrollTop px');
  });

  test('keydown early return when dropdown is hidden', async function(assert) {
	assert.expect(2);
	// No '{{' typed, so dropdown should not open
	await renderComponent();
	await TEXTAREA_PO.typeInTextarea('plain text');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown is hidden');
	// ArrowDown should not change anything when dropdown is hidden
	await triggerKeyEvent('#placeholder-textarea', 'keydown', 'ArrowDown');
	assert.notOk(TEXTAREA_PO.isDropdownVisible, 'Dropdown remains hidden after ArrowDown');
  });
});
