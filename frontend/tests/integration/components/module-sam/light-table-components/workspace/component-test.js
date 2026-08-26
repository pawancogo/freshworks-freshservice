import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import hbs from 'htmlbars-inline-precompile';

module('Integration | Component | module-sam | light-table-components | workspace', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store')
	});

  test('it has workspace in software table',async function(assert) {
    this.model = await this.store.findRecord('workspace', 12);
    await render(hbs`<ModuleSam::LightTableComponents::Workspace
      @value={{this.model}}
    />`);

    assert.dom('[data-test-id="ws-logo"]').exists();
    assert.dom('[data-test-id="workspace-name"]').hasText('Legal Admin');
  });

  test('it doesn`t have workspace value when there is no workspace',async function(assert) {
    this.model = null;
    await render(hbs`<ModuleSam::LightTableComponents::Workspace
      @value={{this.model}}
    />`);

    assert.dom('[data-test-id="ws-logo"]').doesNotExist();
    assert.dom('[data-test-id="workspace-name"]').doesNotExist();
  });
});