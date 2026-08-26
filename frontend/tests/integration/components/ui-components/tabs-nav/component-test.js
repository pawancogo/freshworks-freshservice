import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import TabsNavComponent from 'freshservice/tests/pages/components/ui-components/tabs-nav';

module('Integration | Component | ui-components/tabs-nav', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function() {
    this.set('selectAction', () => {});
    this.set('paneId', 'tab1');
    this.set('activeId', 'tab1');
    this.set('disableTab', false);
    this.set('paneItemClass', 'custom-pane-item-class');
    this.set('hintText', 'Hint Text');
  });

  test('it renders and initializes tab index correctly', async function(assert) {
    await render(hbs`
      <UiComponents::TabsNav
        @paneId={{this.paneId}}
        @activeId={{this.activeId}}
        @disableTab={{this.disableTab}}
        @selectAction={{this.selectAction}}
        @paneItemClass={{this.paneItemClass}}
        @hintText={{this.hintText}}
      >
        Tab 1
      </UiComponents::TabsNav>
    `);

    assert.ok(TabsNavComponent.tab1.isPresent, 'Tab is rendered');
    assert.equal(TabsNavComponent.tab1.href, '#tab1', 'Tab has correct href attribute');
    assert.equal(TabsNavComponent.tab1.role, 'tab', 'Tab has correct role attribute');
		assert.ok(TabsNavComponent.tab1.isActive, 'Tab has active class');
    assert.equal(TabsNavComponent.tab1.text, 'Tab 1', 'Tab has correct text');
    assert.equal(TabsNavComponent.tab1.ariaSelected, 'true', 'Tab has correct aria-selected attribute');
  });

  test('it handles tab click correctly', async function(assert) {
    assert.expect(4);

    this.set('selectAction', (paneId, disableTab, event) => {
      assert.equal(paneId, 'tab1', 'Correct paneId is passed');
      assert.false(disableTab, 'Correct disableTab is passed');
      assert.ok(event instanceof Event, 'Event object is passed');
    });

    await render(hbs`
      <UiComponents::TabsNav
        @paneId={{this.paneId}}
        @activeId={{this.activeId}}
        @disableTab={{this.disableTab}}
        @selectAction={{this.selectAction}}
        @paneItemClass={{this.paneItemClass}}
        @hintText={{this.hintText}}
      >
        Tab 1
      </UiComponents::TabsNav>
    `);

    await TabsNavComponent.tab1.click();
    assert.ok(TabsNavComponent.tab1.isActive, 'Tab has active class after click');
  });

  test('it handles left and right arrow key presses', async function(assert) {
    await render(hbs`
      <div class="tabs">
        <UiComponents::TabsNav
          @paneId="tab1"
          @activeId={{this.activeId}}
          @disableTab={{this.disableTab}}
          @selectAction={{this.selectAction}}
          @paneItemClass={{this.paneItemClass}}
          @hintText={{this.hintText}}
        >
          Tab 1
        </UiComponents::TabsNav>
        <UiComponents::TabsNav
          @paneId="tab2"
          @activeId={{this.activeId}}
          @disableTab={{this.disableTab}}
          @selectAction={{this.selectAction}}
          @paneItemClass={{this.paneItemClass}}
          @hintText={{this.hintText}}
        >
          Tab 2
        </UiComponents::TabsNav>
      </div>
    `);

		await TabsNavComponent.tab1.focus();
    await triggerKeyEvent(TabsNavComponent.tab1.scope, 'keydown', keyStrokes.RIGHT_ARROW);
    assert.equal(document.activeElement.getAttribute('href'), '#tab2', 'Right arrow key moves focus to next tab');

    await TabsNavComponent.tab2.focus();
    await triggerKeyEvent(TabsNavComponent.tab2.scope, 'keydown', keyStrokes.LEFT_ARROW);
    assert.equal(document.activeElement.getAttribute('href'), '#tab1', 'Left arrow key moves focus to previous tab');
  });

  test('it disables tab correctly', async function(assert) {
    this.set('disableTab', true);

    await render(hbs`
      <UiComponents::TabsNav
        @paneId={{this.paneId}}
        @activeId={{this.activeId}}
        @disableTab={{this.disableTab}}
        @selectAction={{this.selectAction}}
        @paneItemClass={{this.paneItemClass}}
        @hintText={{this.hintText}}
      >
        Tab 1
      </UiComponents::TabsNav>
    `);

    assert.ok(TabsNavComponent.tab1.isDisabled, 'Tab has disabled class when disableTab is true');
  });

  test('it correctly assigns the active class based on activeId', async function(assert) {
    this.set('activeId', 'tab2');

    await render(hbs`
      <div class="tabs">
        <UiComponents::TabsNav
          @paneId="tab1"
          @activeId={{this.activeId}}
          @disableTab={{this.disableTab}}
          @selectAction={{this.selectAction}}
          @paneItemClass={{this.paneItemClass}}
          @hintText={{this.hintText}}
        >
          Tab 1
        </UiComponents::TabsNav>
        <UiComponents::TabsNav
          @paneId="tab2"
          @activeId={{this.activeId}}
          @disableTab={{this.disableTab}}
          @selectAction={{this.selectAction}}
          @paneItemClass={{this.paneItemClass}}
          @hintText={{this.hintText}}
        >
          Tab 2
        </UiComponents::TabsNav>
      </div>
    `);

    assert.notOk(TabsNavComponent.tab1.isActive, 'Tab 1 is not active when activeId is tab2');
    assert.ok(TabsNavComponent.tab2.isActive, 'Tab 2 is active when activeId is tab2');
  });
});
