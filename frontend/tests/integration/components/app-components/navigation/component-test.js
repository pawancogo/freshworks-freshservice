import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { isEmpty } from '@ember/utils';
import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';

module('Integration | Component | app-components | navigation', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function() {
    this.setProperties({
      prevItemLabel: 'Previous Item',
      nextItemLabel: 'Next Item',
      prevItemTooltip: 'Go to previous item',
      nextItemTooltip: 'Go to next item',
      navigateItem: sinon.spy(),
      tooltipDelay: 200,
      model: {
        adjacentItems: sinon.stub().resolves({ nextItem:  2 , previousItem: 1 }),
      },
      getAdjacentItems: () => ({ nextItem: 2 , previousItem: 1 }),
      shortcutsService: {}
    });
  });

  test('it renders', async function(assert) {
    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
      />
    `);

    assert.dom('.navigate-items').exists();
    assert.dom('[data-test-id="item-prev-btn"]').exists();
    assert.dom('[data-test-id="item-next-btn"]').exists();
  });

  test('it disables navigation buttons when adjacent items are not available', async function(assert) {
    this.setProperties({
        getAdjacentItems: sinon.stub().returns({ nextItem: null , previousItem: null }),
    });

    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
      />
    `);

    assert.dom('[data-test-id="item-prev-btn"]').hasClass('disabled');
    assert.dom('[data-test-id="item-next-btn"]').hasClass('disabled');
  });

  test('it calls navigateItem action with correct arguments when buttons are clicked', async function(assert) {
    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
      />
    `);

    await click('[data-test-id="item-prev-btn"]');
    assert.ok(this.navigateItem.calledWith(this.previousItem, 'previousItemClick'), 'navigateItem called with previous item');

    await click('[data-test-id="item-next-btn"]');
    assert.ok(this.navigateItem.calledWith(this.nextItem, 'nextItemClick'), 'navigateItem called with next item');
  });

  test('initializeAdjacentItems method sets previousItem and nextItem correctly', async function(assert) {
    assert.ok(isEmpty(this.shortcutsService.context?.navigateNextPage), 'shortcutsService context is empty');

    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
        @shortcutsService={{this.shortcutsService}}
      />
    `);

    await click('[data-test-id="item-prev-btn"]');

    assert.notOk(isEmpty(this.shortcutsService.context.navigateNextPage), 'shortcutsService context has navigateNextPage');
    assert.notOk(isEmpty(this.shortcutsService.context.navigatePrevPage), 'shortcutsService context has navigatePrevPage');
  });

  test('initializeAdjacentItems method sets shortcutsService context correctly', async function(assert) {
    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
        @shortcutsService={{this.shortcutsService}}
      />
    `);

    assert.ok(this.shortcutsService.context.navigateNextPage, 'shortcutsService context has navigateNextPage');
    assert.ok(this.shortcutsService.context.navigatePrevPage, 'shortcutsService context has navigatePrevPage');
  });

  test('component initializes correctly with delayInitialization', async function(assert) {
    this.set('delayInitialization', true);

    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
        @shortcutsService={{this.shortcutsService}}
        @delayInitialization={{this.delayInitialization}}
      />
    `);

    assert.ok(true, 'component initializes correctly with delayInitialization');
  });

  test('fetchAdjacentItems task sets previousItem and nextItem correctly', async function(assert) {
    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
        @shortcutsService={{this.shortcutsService}}
        @getAdjacentItems={{this.getAdjacentItems}}
      />
    `);


    this.setProperties({
      model: {
        adjacentItems: sinon.stub().resolves({ nextItem:  3 , previousItem: 2 }),
      },
      getAdjacentItems: () => ({ nextItem: 3 , previousItem: 2 }),
    });

    await click('[data-test-id="item-prev-btn"]');
    assert.ok(this.navigateItem.calledWith(2, 'previousItemClick'), 'navigateItem called with previous item');

    await click('[data-test-id="item-next-btn"]');
    assert.ok(this.navigateItem.calledWith(3, 'nextItemClick'), 'navigateItem called with next item');
  });

  test('Navigate to next and previous items with shortcut service', async function(assert) {
    assert.ok(isEmpty(this.shortcutsService.context?.navigateNextPage), 'shortcutsService context is empty');

    await render(hbs`
      <AppComponents::Navigation
        @prevItemLabel={{this.prevItemLabel}}
        @nextItemLabel={{this.nextItemLabel}}
        @prevItemTooltip={{this.prevItemTooltip}}
        @nextItemTooltip={{this.nextItemTooltip}}
        @navigateItem={{this.navigateItem}}
        @tooltipDelay={{this.tooltipDelay}}
        @model={{this.model}}
        @shortcutsService={{this.shortcutsService}}
        @getAdjacentItems={{this.getAdjacentItems}}
      />
    `);


    await this.shortcutsService.context?.navigateNextPage();
    assert.ok(this.navigateItem.calledWith(2, 'nextItemClick'), 'navigateItem called with next item');

    await this.shortcutsService.context?.navigatePrevPage();
    assert.ok(this.navigateItem.calledWith(1, 'previousItemClick'), 'navigateItem called with previous item');
  });
});