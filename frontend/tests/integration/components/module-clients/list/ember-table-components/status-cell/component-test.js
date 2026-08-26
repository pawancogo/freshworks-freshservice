import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

module('Integration | Component | Clients | List | EmberTableComponents | StatusCell', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  test('it renders the client status with correct class and label', async function (assert) {
    const status = 'active'; 
    this.set('value', CLIENT_STATES.active);

    await render(hbs`<ModuleClients::List::EmberTableComponents::StatusCell @value={{this.value}} />`);

    assert
      .dom('.client-status-cell')
      .hasClass(`${status}-state`, `The component has the correct class "${status}-state"`);

    assert
      .dom('.client-status-cell')
      .hasAttribute(
        'aria-label',
        this.intl.t(`fs.clients.list.status.${status}`),
        'The aria-label is correctly generated'
      );

    assert
      .dom('.client-status-cell')
      .hasText(this.intl.t(`fs.clients.list.status.${status}`), 'The component renders the correct status');
  });

  test('it does not render anything if @value is not passed', async function (assert) {
    await render(hbs`<ModuleClients::List::EmberTableComponents::StatusCell />`);

    assert.dom('.client-status-cell').doesNotExist('The component does not render when @value is not provided');
  });
});