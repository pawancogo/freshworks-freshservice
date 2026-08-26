import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | admin/instance-management/config-sets/summary/list/comments-cell', function(hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function() {
    // Remove any existing tippy-box elements from previous tests
    document.querySelectorAll('.tippy-box').forEach(el => el.remove());
  });

  test('it renders empty when no validation message is provided', async function(assert) {
    this.set('row', { validationMessage: null });

    await render(hbs`
     <Admin::InstanceManagement::ConfigSets::Summary::List::CommentsCell 
       @row={{this.row}}
     />
    `);

    assert.dom('.tooltip-wrapper').doesNotExist('Should not render tooltip wrapper when validationMessage is null');
  });

  test('it renders validation message without separator', async function(assert) {
		assert.expect(4);
    this.set('row', {
      validationMessage: 'System error occurred. Try again.'
    });

    await render(hbs`
     <Admin::InstanceManagement::ConfigSets::Summary::List::CommentsCell 
       @row={{this.row}}
     />
    `);

    assert.dom('.tooltip-wrapper').exists('Should render tooltip wrapper');
    assert.dom('.tooltip-wrapper').hasText('System error occurred. Try again.', 'Should display the plain message');
    
    // Trigger mouse enter to show tooltip
    await triggerEvent('.tooltip-wrapper', 'mouseenter');
    
    // Find the tippy instance in the DOM (appended to body)
    const tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on hover');
    assert.equal(tippyInstance.querySelector('.tippy-content').textContent.trim(), 
      'System error occurred. Try again.', 'Tooltip has correct text');
  });

  test('it splits multiple messages with separator for tooltip', async function(assert) {
    assert.expect(4);
    this.set('row', {
      validationMessage: 'system error.-\n-try again.-\n-Sorry for inconvenience caused.'
    });

    await render(hbs`
     <Admin::InstanceManagement::ConfigSets::Summary::List::CommentsCell 
       @row={{this.row}}
     />
    `);

    assert.dom('.tooltip-wrapper').exists('Should render tooltip wrapper');
    assert.dom('.tooltip-wrapper').hasText('system error. try again. Sorry for inconvenience caused.', 
      'Should display all messages without separator in plain view');
    
    // Trigger mouse enter to show tooltip
    await triggerEvent('.tooltip-wrapper', 'mouseenter');
    
    // Find the tippy instance in the DOM (appended to body)
    const tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on hover');
    
    // Check that tooltip contains HTML line breaks for multi-line display
    const tooltipContent = tippyInstance.querySelector('.tippy-content');
    assert.strictEqual(tooltipContent.innerHTML, 'system error.<br>try again.<br>Sorry for inconvenience caused.', 
      'Should join messages with <br/> tags');
  });
});

