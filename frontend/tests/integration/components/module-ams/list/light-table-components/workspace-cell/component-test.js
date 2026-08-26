import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-ams/list/table-components/workspace-cell', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store')
	});

	test('it has workspace in software table',async function(assert) {
    this.model = await this.store.findRecord('workspace', 12);
    await render(hbs`<ModuleAms::List::LightTableComponents::WorkspaceCell
      @value={{this.model.id}}
    />`);
    assert.dom('[data-test-id="ws-logo"]').exists();
    assert.dom('[data-test-id="workspace-name"]').hasText('Legal Admin');
  });
});
