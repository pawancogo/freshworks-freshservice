import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-workloads/manage-assignment-slider/empty-state', function(hooks) {
  setupRenderingTest(hooks);

  test('it should render the passed empty message', async function(assert) {
		this.set('emptyMessage', 'No Assignment found');
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::EmptyState @emptyMessage={{this.emptyMessage}}/>`);
		let messageDom = this.element.querySelector('[data-test-id="wlm-mas-empty-state-message"]');
		assert.equal(messageDom.textContent.trim(), 'No Assignment found');

		this.set('emptyMessage', 'No Search found for');
		assert.equal(messageDom.textContent.trim(), 'No Search found for');
  });
});
