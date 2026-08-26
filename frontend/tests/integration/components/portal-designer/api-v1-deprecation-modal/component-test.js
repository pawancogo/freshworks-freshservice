import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import Service from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import VersionOptions from 'freshservice/tests/pages/components/portal-designer/version-options';

const MOCK_MODEL = {
  hasError: false,
};

const BUILDER_SERVICE_STUB = Service.extend({
  currentModel: MOCK_MODEL
});

module('Integration | Component | portal-designer | api-v1-deprecation-modal', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
  });

  test('it renders modal with API V1 deprecation details model', async function (assert) {
    setProperties(this, {
      showApiV1DeprecationModal: true,
      toggleApiV1DeprecationModal: () => {
        this.set('showApiV1DeprecationModal', !this.showApiV1DeprecationModal);
      },
    });
    await render(hbs`<PortalDesigner::ApiV1DeprecationModal
      @isVisible={{this.showApiV1DeprecationModal}}
      @toggleApiV1DeprecationModal={{this.toggleApiV1DeprecationModal}}
    />`);
    assert.equal(VersionOptions.saveModal.title, this.intl.t("portal_designer.api_v1_deprecation.modal_heading"), 'Save Portal title rendered');
    assert.ok(VersionOptions.saveModal.body);
    assert.ok(VersionOptions.saveModal.link);
  });

  test('it closes API V1 deprecated modal on close click', async function (assert) {
    setProperties(this, {
      showApiV1DeprecationModal: true,
      toggleApiV1DeprecationModal: () => {
        this.set('showApiV1DeprecationModal', !this.showApiV1DeprecationModal);
      },
    });
    await render(hbs`
    <PortalDesigner::PlaceholderModal
      @isVisible={{this.showApiV1DeprecationModal}}
      @toggleApiV1DeprecationModal={{this.toggleApiV1DeprecationModal}}
    />`);

    await VersionOptions.saveModal.closeClick;

    assert.notOk(VersionOptions.saveModal.isVisible, 'modal closed');
  })

});
