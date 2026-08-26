import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import EmptyOptionComponent from 'freshservice/tests/pages/components/ui-components/dropdown/empty-option'

const EMPTY_TEXT = "(empty)";

module('Integration | Component | ui-components/dropdown/empty-option', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks, { fs: { common: { empty_option: EMPTY_TEXT } } });

	hooks.beforeEach(function() {
    this.set('select', {
      isOpen: true,
      results: [],
      selected: [],
      actions: {
        choose: () => {},
        close: () => {}
      }
    });
  });

  test('it shows empty option when no results are found', async function(assert) {
    await render(hbs`
      <UiComponents::Dropdown::EmptyOption
        @select={{this.select}}
      />
    `);

    assert.ok(EmptyOptionComponent.isVisible, 'Empty option is visible');
    assert.equal(EmptyOptionComponent.text, EMPTY_TEXT, 'Empty option text is correct');
  });

	test('it does not show empty option when there are results', async function(assert) {
    this.set('select', {
      isOpen: true,
      results: [{ id: 1, value: 'Option 1' }],
      selected: [],
      actions: {
        choose: () => {},
        close: () => {}
      }
    });

    await render(hbs`
      <UiComponents::Dropdown::EmptyOption
        @select={{this.select}}
      />
    `);

    assert.notOk(EmptyOptionComponent.isVisible, 'Empty option is not visible');
  });

  test('it does not show empty option when it is already selected', async function(assert) {
    this.set('select', {
      isOpen: true,
      results: [],
      selected: [{ id: -1, value: EMPTY_TEXT }],
      actions: {
        choose: () => {},
        close: () => {}
      }
    });

    await render(hbs`
      <UiComponents::Dropdown::EmptyOption
        @select={{this.select}}
      />
    `);

    assert.notOk(EmptyOptionComponent.isVisible, 'Empty option is not visible');
  });

  test('it chooses the empty option and closes the dropdown on click', async function(assert) {
    assert.expect(2);

    this.set('select', {
      isOpen: true,
      results: [],
      selected: [],
      actions: {
        choose: (option) => {
          assert.deepEqual(option, { id: -1, value: EMPTY_TEXT, name: EMPTY_TEXT }, 'Empty option is chosen');
        },
        close: () => {
          assert.ok(true, 'Dropdown is closed');
        }
      }
    });

    await render(hbs`
      <UiComponents::Dropdown::EmptyOption
        @select={{this.select}}
      />
    `);

    await EmptyOptionComponent.click();
  });

});
