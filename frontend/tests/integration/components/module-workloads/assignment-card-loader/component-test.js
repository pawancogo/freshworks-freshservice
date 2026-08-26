import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-workloads/assignment-card-loader', function(hooks) {
  setupRenderingTest(hooks);

  test('it should renders the component', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCardLoader />`);
		assert.dom('.assignment-card-loader').exists();
  });
});
