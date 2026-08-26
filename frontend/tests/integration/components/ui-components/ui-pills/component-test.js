import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import uiPills from 'freshservice/tests/pages/components/ui-components/ui-pills';

const PILL_VALUES = ['Azure', 'OKTA', 'Gsuite', 'AWS', 'Authy'];
const MAX_DISPLAY_COUNT = 2;

module('Integration | Component | ui-components/ui-pills', function(hooks) {
  setupRenderingTest(hooks);

  test('it renders "-" when passed value is empty', async function(assert) {
    // Arrange
    this.set('value', null);

    // Act
    await render(hbs`
      <UiComponents::UiPills 
        @value={{this.value}}>
      </UiComponents::UiPills>
    `);

    // Assert
    assert.equal(uiPills.pillsEmptyText, '-', '- rendered when empty value is passed');
  });

  test('when no max count is passed with value, default to be taken as 1', async function(assert) {
    // Arrange
    this.set('value', ['Azure', 'OKTA']);

    // Act
    await render(hbs`
      <UiComponents::UiPills 
        @value={{this.value}}>
      </UiComponents::UiPills>
    `);

    // Assert
    assert.equal(uiPills.visiblePills[0].text, 'Azure', 'static pills verification');
    assert.equal(uiPills.remainingPillsCount, '+1', 'remaining pill count verification');
    assert.equal(uiPills.visiblePills.length, '1', 'max count taken as 1 by default');
  });

  test('when number of pills is equal to the maxcount passed, remaining pills button should be hidden', async function(assert) {
    // Arrange
    this.set('value', ['Azure', 'OKTA']);
    this.set('column', {maxDisplayCount: MAX_DISPLAY_COUNT});

    // Act
    await render(hbs`
      <UiComponents::UiPills 
        @value={{this.value}}
        @column={{this.column}}>
      </UiComponents::UiPills>
    `);

    // Assert
    assert.notOk(uiPills.isRemainingPillsButtonVisible, 'remaining pills button hidden');
  });

  test('it renders given number of pills statically and rest on hover when corresponding configuration is passed', async function(assert) {
    // Arrange
    this.set('value', PILL_VALUES);
    this.set('maxDisplayCount', MAX_DISPLAY_COUNT);

    // Act
    await render(hbs`
      <UiComponents::UiPills 
        @value={{this.value}}
        @maxDisplayCount={{this.maxDisplayCount}}>
      </UiComponents::UiPills>
    `);

    // Assert
    assert.equal(uiPills.visiblePills[0].text, 'Azure', 'static pills verification');
    assert.equal(uiPills.visiblePills[1].text, 'OKTA', 'static pills verification');
    assert.equal(uiPills.remainingPillsCount, `+${PILL_VALUES.length-MAX_DISPLAY_COUNT}`, 'remaining pill count verification');

    // Act
    await uiPills.checkRemainingPills();

    // Assert
    assert.equal(uiPills.pillsOnHover[0].text, 'Gsuite', 'hover pills verification');
    assert.equal(uiPills.pillsOnHover[1].text, 'AWS', 'hover pills verification');
    assert.equal(uiPills.pillsOnHover[2].text, 'Authy', 'hover pills verification');
  });
});
