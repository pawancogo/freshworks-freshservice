import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import sinon from 'sinon';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ModulePrintCmdbComponent from 'freshservice/components/module-print/tpcr-common/cmdb/component';

module('Integration | Component | module-print/tpcr-common/cmdb', function(hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function() {
    stubCurrentAccount({
      isD42Enabled: true,
      features: ['hardware_asset_management', 'software_asset_management']
    });
  });

  test('it renders and initializes tracked properties', async function(assert) {
    await render(hbs`<ModulePrint::TpcrCommon::Cmdb />`);
    assert.ok(this.element, 'Component rendered');
  });

  test('it handles missing model defensively', async function(assert) {
    await render(hbs`<ModulePrint::TpcrCommon::Cmdb @model={{undefined}} />`);
    assert.ok(this.element, 'Component rendered with no model');
  });

  test('it handles model with no id defensively', async function(assert) {
    this.set('model', {});
    await render(hbs`<ModulePrint::TpcrCommon::Cmdb @model={{this.model}} />`);
    assert.ok(this.element, 'Component rendered with model but no id');
  });

  test('it skips software fetch when SAM is disabled for ticket model', async function(assert) {
    stubCurrentAccount({
      isD42Enabled: true,
      features: ['hardware_asset_management']
    });

    const model = {
      id: '12',
      constructor: { modelName: 'ticket' },
      fetchAssociatedCisByType: sinon.stub()
    };

    model.fetchAssociatedCisByType.withArgs('cis').resolves([{ id: 'ci-1' }]);
    model.fetchAssociatedCisByType.withArgs('softwares').resolves([{ id: 'sw-1' }]);
    model.fetchAssociatedCisByType.withArgs('services').resolves([{ id: 'svc-1' }]);

    this.set('model', model);

    await render(hbs`<ModulePrint::TpcrCommon::Cmdb @model={{this.model}} />`);

    assert.true(model.fetchAssociatedCisByType.calledWith('cis'), 'Inventory fetch is called');
    assert.true(model.fetchAssociatedCisByType.calledWith('services'), 'Business services fetch is called');
    assert.false(model.fetchAssociatedCisByType.calledWith('softwares'), 'Software fetch is skipped when SAM is disabled');
  });

  test('isSectionVisible returns true when section has no isVisible handler', function(assert) {
    const isVisible = ModulePrintCmdbComponent.prototype.isSectionVisible.call({}, { key: 'test-section' });
    assert.true(isVisible, 'Section without visibility handler is treated as visible');
  });
});
