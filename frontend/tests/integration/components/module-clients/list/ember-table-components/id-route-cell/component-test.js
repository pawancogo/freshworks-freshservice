import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import ClientListPage from 'freshservice/tests/pages/components/module-clients/new-client';

module('Integration | Component | Clients | List | EmberTableComponents | IdRouteCell', function (hooks) {
  setupRenderingTest(hooks);

  test('it renders the client ID with the correct prefix and links to the route', async function (assert) {
    const clientId = '12345';
    this.set('value', clientId);

    // Act
    await render(hbs`
      <ModuleClients::List::EmberTableComponents::IdRouteCell 
        @value={{this.value}} 
      />
    `);

    const linkElement = this.element.querySelector('.client-id-cell');
    const href = linkElement.getAttribute('href');

    assert.ok(
      href.endsWith(`/a/clients/${clientId}`),
      `The href "${href}" ends with "/a/clients/${clientId}"`
    );
  });

  test('it does not render anything if @value is not passed', async function (assert) {
    // Act
    await render(hbs`
      <ModuleClients::List::EmberTableComponents::IdRouteCell />
    `);

    // Assert
    assert.notOk(ClientListPage.clientIdCellIsPresent, 'The component does not render when @value is not provided');
  });
});