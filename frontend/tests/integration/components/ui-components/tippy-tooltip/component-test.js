import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | ui-components | tippy-tooltip', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function() {
    // Remove any existing tippy-box elements from previous tests
    document.querySelectorAll('.tippy-box').forEach(el => el.remove());
  });

  test('it renders a basic tooltip with text', async function(assert) {
    assert.expect(3);
    this.set('tooltipText', 'This is a tooltip');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    assert.dom('button').exists('Button element is rendered');
    
    // Trigger mouse enter to show tooltip
    await triggerEvent('button', 'mouseenter');
    
    // Find the tippy instance in the DOM (appended to body)
    const tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on hover');
    assert.equal(tippyInstance.querySelector('.tippy-content').textContent.trim(), 'This is a tooltip', 'Tooltip has correct text');
  });

  test('it sets different placement options', async function(assert) {
    assert.expect(2);
    this.set('tooltipText', 'Tooltip text');
    this.set('placement', 'bottom');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @side={{this.placement}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    
    
    const tippyInstance = document.querySelector('.tippy-box');
    assert.strictEqual(tippyInstance.getAttribute('data-placement'), 'bottom', 'Tooltip has correct placement');
    
    // Change placement and verify
    this.set('placement', 'top');
    await render(hbs`
        <UiComponents::TippyTooltip @text={{this.tooltipText}} @side={{this.placement}}>
            <button>Hover me</button>
        </UiComponents::TippyTooltip>
        `);    
    await triggerEvent('button', 'mouseenter');
    
    const updatedTippyInstance = document.querySelector('.tippy-box');
    assert.strictEqual(updatedTippyInstance.getAttribute('data-placement'), 'top', 'Tooltip placement updated correctly');
  });

  test('it respects the arrow option', async function(assert) {
    assert.expect(2);
    this.set('tooltipText', 'Tooltip text');
    this.set('showArrow', false);

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @arrow={{this.showArrow}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    
    const tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance.querySelector('.tippy-arrow'), 'Arrow is not shown when arrow=false');
    
    // Change arrow to true and verify
    this.set('showArrow', true);
    await render(hbs`
        <UiComponents::TippyTooltip @text={{this.tooltipText}} @arrow={{this.showArrow}}>
            <button>Hover me</button>
        </UiComponents::TippyTooltip>
        `);    
    await triggerEvent('button', 'mouseenter');
    
    const updatedTippyInstance = document.querySelector('.tippy-box');
    assert.ok(updatedTippyInstance.querySelector('.tippy-arrow'), 'Arrow is shown when arrow=true');
  });

  test('it supports manual control with isShown property', async function(assert) {
    assert.expect(4);
    this.set('tooltipText', 'Manually controlled tooltip');
    this.set('isShown', false);

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @isShown={{this.isShown}}>
        <button>Click me</button>
      </UiComponents::TippyTooltip>
    `);

    // Initially not shown
    let tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not shown initially because isShown=false');
    
    // Show the tooltip
    this.set('isShown', true);
    await settled();
    
    tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown when isShown=true');
    assert.equal(window.getComputedStyle(tippyInstance).visibility, 'visible', 'Tooltip is visible when isShown=true');
    assert.equal(tippyInstance.querySelector('.tippy-content').textContent.trim(), 'Manually controlled tooltip', 'Tooltip has correct text');
  });

  test('it supports HTML content through block usage', async function(assert) {
    assert.expect(4);
    await render(hbs`
      <UiComponents::TippyTooltip>
        <:target>
          <button>Hover me</button>
        </:target>
        <:tooltip>
          <div class="custom-tooltip-content">
            <strong>Bold text</strong>
            <p>Paragraph</p>
          </div>
        </:tooltip>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    
    
    const tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on hover');
    const content = tippyInstance.querySelector('.tippy-content');
    assert.ok(content.querySelector('.custom-tooltip-content'), 'Custom tooltip content is rendered');
    assert.ok(content.querySelector('strong'), 'HTML structure is preserved');
    assert.equal(content.querySelector('strong').textContent.trim(), 'Bold text', 'HTML content has correct text');
  });

  test('it adds wrapper classes correctly', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Tooltip with wrapper class');
    this.set('wrapperClass', 'custom-wrapper-class');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @wrapperClass={{this.wrapperClass}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    const wrapper = document.querySelector('span.custom-wrapper-class');
    assert.ok(wrapper, 'Wrapper class is applied correctly on the outer span');
  });

  test('it handles focus events for accessibility', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Accessible tooltip');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Focus me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'focus');
    
    let tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on focus');
  });

  test('it handles custom delay', async function(assert) {
    assert.expect(2);
    this.set('tooltipText', 'Delayed tooltip');
    this.set('delay', 200);

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @delay={{this.delay}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    
    // Immediately after mouseenter, tooltip should not be visible yet
    let tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not immediately visible with delay');
    
    // After waiting, tooltip should be visible
    await new Promise(resolve => setTimeout(resolve, this.delay + 50));
    await settled();
    
    tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is visible after delay');
  });

  test('it supports offset customization', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Offset tooltip');
    this.set('tooltipOffset', 20);

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @offset={{this.tooltipOffset}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    
    const tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on hover');
  });

  test('it handles RTL layout correctly', async function(assert) {
    assert.expect(1);
    // Set up RTL
    document.querySelector('html').setAttribute('dir', 'rtl');
    
    this.set('tooltipText', 'RTL tooltip');
    this.set('placement', 'right');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @side={{this.placement}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    
    
    const tippyInstance = document.querySelector('.tippy-box');
    assert.equal(tippyInstance.getAttribute('data-placement'), 'left', 'Right placement becomes left in RTL mode');
    
    // Restore LTR
    document.querySelector('html').setAttribute('dir', 'ltr');
  });

  test('it does not render tooltip when disabled', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Disabled tooltip');
    this.set('isDisabled', true);

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @disabled={{this.isDisabled}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');
    const tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not shown when disabled');
  });

  test('it does not render tooltip when text/content is missing', async function(assert) {
    assert.expect(1);
    await render(hbs`
      <UiComponents::TippyTooltip>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    await triggerEvent('button', 'mouseenter');
    const tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not shown when text/content is missing');
  });

  test('it handles non-existent targetId gracefully', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Tooltip');
    this.set('targetId', 'non-existent-id');
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @targetId={{this.targetId}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    await triggerEvent('button', 'mouseenter');
    assert.dom('.tippy-box').doesNotExist('Tooltip is not shown when targetId does not exist');
  });

  test('it handles parent targetMode with no parentElement', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Tooltip');
    this.set('targetMode', 'parent');
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @targetMode={{this.targetMode}}>
        <button id="no-parent">Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    // Remove parentElement
    const button = document.getElementById('no-parent');
    button.parentElement.removeChild(button);
    await triggerEvent(button, 'mouseenter');
    assert.dom('.tippy-box').doesNotExist('Tooltip is not shown when parentElement is missing');
  });

  test('it falls back to target when no focusable element is found', async function(assert) {
    assert.expect(1);
    this.set('tooltipText', 'Tooltip');
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <div id="no-focusable">No focusable</div>
      </UiComponents::TippyTooltip>
    `);
    await triggerEvent('#no-focusable', 'mouseenter');
    const tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown even if no focusable element is found');
  });

  test('it calls onShow and onMount callbacks', async function(assert) {
    assert.expect(2);
    this.set('tooltipText', 'Callback tooltip');
    this.set('onShow', (instance) => {
      assert.ok(instance, 'onShow callback is called with instance');
    });
    this.set('onMount', (instance) => {
      assert.ok(instance, 'onMount callback is called with instance');
    });
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @onShow={{this.onShow}} @onMount={{this.onMount}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    await triggerEvent('button', 'mouseenter');
  });

  test('it returns early when disabled and content is missing', async function(assert) {
    assert.expect(1);
    this.set('isDisabled', true);
    await render(hbs`
      <UiComponents::TippyTooltip @disabled={{this.isDisabled}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    await triggerEvent('button', 'mouseenter');
    const tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not shown when disabled and no content');
  });

  test('it returns early when no content is provided', async function(assert) {
    assert.expect(1);
    await render(hbs`
      <UiComponents::TippyTooltip>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    await triggerEvent('button', 'mouseenter');
    const tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not shown when no content is provided');
  });

  test('it handles setupTooltip method with various edge cases', async function(assert) {
    assert.expect(3);
    
    // Test with null element
    this.set('tooltipText', 'Edge case tooltip');
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}} @targetId="non-existent">
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    
    let tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'No tooltip when target element is null');
    
    // Test with empty content
    this.set('tooltipText', '');
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    
    await triggerEvent('button', 'mouseenter');
    tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'No tooltip when content is empty');
    
    // Test with valid content
    this.set('tooltipText', 'Valid content');
    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);
    
    await triggerEvent('button', 'mouseenter');
    tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip shows with valid content');
  });

  test('it strips script tags from tooltip text content', async function(assert) {
    assert.expect(2);
    this.set('tooltipText', 'Hello <script>alert("xss")</script>World');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');

    const tippyContent = document.querySelector('.tippy-content');
    assert.ok(tippyContent, 'Tooltip is rendered');
    assert.notOk(tippyContent.innerHTML.includes('<script>'), 'Script tags are stripped from content');
  });

  test('it strips event handler attributes from tooltip content', async function(assert) {
    assert.expect(2);
    this.set('tooltipText', '<b onmouseover="alert(1)">Bold</b>');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');

    const tippyContent = document.querySelector('.tippy-content');
    assert.ok(tippyContent, 'Tooltip is rendered');
    assert.notOk(tippyContent.innerHTML.includes('onmouseover'), 'Event handler attributes are stripped');
  });

  test('it preserves allowed HTML tags after sanitization', async function(assert) {
    assert.expect(3);
    this.set('tooltipText', '<strong>Bold</strong> and <em>italic</em> and <span class="highlight">span</span>');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');

    const tippyContent = document.querySelector('.tippy-content');
    assert.ok(tippyContent.querySelector('strong'), 'Allowed <strong> tag is preserved');
    assert.ok(tippyContent.querySelector('em'), 'Allowed <em> tag is preserved');
    assert.ok(tippyContent.querySelector('span.highlight'), 'Allowed <span> with class attribute is preserved');
  });

  test('it strips onerror from img tag in @text (XSS payload)', async function(assert) {
    assert.expect(3);
    this.set('tooltipText', '">]<img src=x onerror=alert(document.cookie)>');

    await render(hbs`
      <UiComponents::TippyTooltip @text={{this.tooltipText}}>
        <button>Hover me</button>
      </UiComponents::TippyTooltip>
    `);

    await triggerEvent('button', 'mouseenter');

    const tippyContent = document.querySelector('.tippy-content');
    assert.ok(tippyContent, 'Tooltip is rendered');
    assert.ok(tippyContent.querySelector('img'), 'img tag is preserved (safe without handler)');
    assert.notOk(tippyContent.innerHTML.includes('onerror'), 'onerror handler is stripped');
  });

});