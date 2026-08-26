import { module, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-tickets/details/conversation-actions/editor-field/selected-option', function(hooks) {
  setupRenderingTest(hooks);

  skip('it renders', async function(assert) {
    // Set any properties with this.set('myProperty', 'value');
    // Handle any actions with this.set('myAction', function(val) { ... });

    await render(hbs`<ModuleTickets::Details::ConversationActions::EditorField::SelectedOption />`);

    assert.equal(this.element.textContent.trim(), '');

    // Template block usage:
    await render(hbs`
      <ModuleTickets::Details::ConversationActions::EditorField::SelectedOption>
        template block text
      </ModuleTickets::Details::ConversationActions::EditorField::SelectedOption>
    `);

    assert.equal(this.element.textContent.trim(), 'template block text');
  });
});
