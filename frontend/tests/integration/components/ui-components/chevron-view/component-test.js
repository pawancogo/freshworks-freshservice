import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, triggerEvent } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import ChevronView from 'freshservice/tests/pages/components/ui-components/chevron-view';

const ZERO_PX = '0px';

async function renderComponent() {
  await render(hbs`
    <UiComponents::ChevronView 
      @model={{this.model}}
      @statusList={{this.statusList}}
      @registeredCallbacks={{this.registeredCallbacks}}
    />`
  );
}

async function getComponentProps(store, config = {}) {
  let model = await store.findRecord('change', 1);
  let lifecycle = await store.findRecord('change-lifecycle', 1, {
    adapterOptions: { workspaceId: 1 }
  });

  return {
    model,
    statusList: lifecycle.stateList,
    registeredCallbacks: {},
    ...config
  }
}

module('Integration | Component | ui-components/chevron-view', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('changes');
  });

  test('Should render chevron view and able to navigate', async function(assert) {
    let change = this.server.create('change', { state_flow_id: 1, state_traversal: [1], status: 1 });
    this.server.create('change-lifecycle');

    setProperties(this, await getComponentProps(this.store, {
      parentModel: change
    }));

    await renderComponent();

    assert.ok(ChevronView.exists);
    assert.equal(ChevronView.stages, 15);
    assert.equal(ChevronView.getChevronLeft(), ZERO_PX);
    await ChevronView.navigateRight();
    assert.notEqual(ChevronView.getChevronLeft(), ZERO_PX);
    await ChevronView.navigateLeft();
    assert.equal(ChevronView.getChevronLeft(), ZERO_PX);
  });

  test('Should scroll into view when status is in middle of chevron view', async function(assert) {
    let change = this.server.create('change', { state_flow_id: 1, state_traversal: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], status: 10 });
    this.server.create('change-lifecycle');

    setProperties(this, await getComponentProps(this.store, {
      parentModel: change
    }));

    await renderComponent();

    assert.ok(ChevronView.exists);
    assert.equal(ChevronView.stages, 15);
    await ChevronView.navigateRight();
    assert.notEqual(ChevronView.getChevronLeft(), ZERO_PX);
  });

  test('Should scroll to both ends and check if buttons get disabled', async function(assert) {
    let change = this.server.create('change', { state_flow_id: 1, state_traversal: [1], status: 1 });
    this.server.create('change-lifecycle', 'withStateList', { state_list_length: 10 });

    setProperties(this, await getComponentProps(this.store, {
      parentModel: change
    }));

    await renderComponent();

    assert.ok(ChevronView.exists);
    await triggerEvent(document.querySelector('.chevron-state'), 'mouseenter');
    assert.ok(ChevronView.tooltipExists);
    assert.equal(ChevronView.stages, 10);
    await ChevronView.navigateRight();
    await ChevronView.navigateRight();
    await ChevronView.navigateRight();
    await ChevronView.navigateRight();
    assert.ok(ChevronView.navigateRightDisabled);
    await ChevronView.navigateLeft();
    await ChevronView.navigateLeft();
    await ChevronView.navigateLeft();
    await ChevronView.navigateLeft();
    assert.ok(ChevronView.navigateLeftDisabled);
  });
});
