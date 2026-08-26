import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent, find } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';

// original author: aravindhan.jegajeevanram@freshworks.com
module('Integration | Component | Clients | List | EmberTableComponents | NameCell', function (hooks) {
  setupRenderingTest(hooks);

  test('it renders the client name and client logo component', async function (assert) {
    const clientName = 'John Doe';
    this.set('value', clientName);
    this.set('row', {
      id: 1,
      name: clientName,
      workspaceLogo: null
    });

    await render(hbs`<ModuleClients::List::EmberTableComponents::NameCell @value={{this.value}} @row={{this.row}} />`);
    
    assert
      .dom('.client-name-cell-link > .ws-logo-name-wrapper')
      .exists({ count: 1 }, 'the workspace logo is rendered');

    assert
      .dom('.ws-name')
      .includesText(clientName, 'The component receives the correct name');
  });

  test('it should show tooltip only when the clientname is truncated with ellipsis', async function (assert) {
    const clientName = 'This is a lengthy client name that should be truncated with ellipsis';
    this.set('value', clientName);
    this.set('row', {
      id: 1,
      name: clientName,
      workspaceLogo: null
    });

    await render(hbs`<ModuleClients::List::EmberTableComponents::NameCell @value={{this.value}} @row={{this.row}} />`);
    
    let clientNameElement = find('.ws-name');
    clientNameElement.style.width = '100px';

    await triggerEvent('.ws-name', 'mouseenter');

    // Find the tippy instance in the DOM (appended to body)
    let tippyInstance = document.querySelector('.tippy-box');
    assert.ok(tippyInstance, 'Tooltip is shown on hover when ellipsis is active for client name');
    assert.equal(tippyInstance.querySelector('.tippy-content').textContent.trim(), clientName, 'Tooltip shows client name');

    this.set('row.name', 'John Doe');// change the client name to a short name

    await render(hbs`<ModuleClients::List::EmberTableComponents::NameCell @value={{this.value}} @row={{this.row}} />`);

    await triggerEvent('.ws-name', 'mouseenter');

    tippyInstance = document.querySelector('.tippy-box');
    assert.notOk(tippyInstance, 'Tooltip is not shown on hover when ellipsis is not active for client name');
  });

  test('it does not render anything if @value is not passed', async function (assert) {
    await render(hbs`<ModuleClients::List::EmberTableComponents::NameCell />`);

    assert
      .dom('.client-name-cell')
      .doesNotExist(
        'The component does not render when @value is not provided'
      );
  });
});
