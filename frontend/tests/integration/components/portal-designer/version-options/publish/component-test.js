import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import VersionOptions from 'freshservice/tests/pages/components/portal-designer/version-options';

const PUBLISH_MODAL_SUBMIT_SELECTOR = '.portal-designer-modal.publish-modal .ember-modal-footer [data-test-id="modal-submit"]';
const PUBLISH_MODAL_CANCEL_SELECTOR = '.portal-designer-modal.publish-modal .ember-modal-footer [data-test-id="modal-cancel"]';
const PUBLISH_MODAL_SCOPE = '.portal-designer-modal.publish-modal';

const MOCK_MODEL = {
  hasError: false,
  modifiedPages: ['portal_home'],
  supportV1mspEnabled: false,
  tryItOut: false
};

const BUILDER_SERVICE_STUB = Service.extend({
  intl: service(),
  currentModel: MOCK_MODEL,
  get modifiedPages() {
    return this.currentModel.modifiedPages.map((page) => this.intl.t(`portal_designer.${page}`));
  }
});

module('Integration | Component | portal-designer/version-options/publish', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
  });

  test('it renders publish model', async function(assert) {
    await render(hbs`<PortalDesigner::VersionOptions::Publish
      @isVisible={{true}}
      @togglePublishModal={{false}}
    />`);
    assert.equal(VersionOptions.publishModal.title, this.intl.t("portal_designer.publish_portal"), 'Publish Portal title rendered');
    assert.ok(VersionOptions.confirmProceedExist);
    assert.equal(VersionOptions.publishModal.publishButtonDisabled, false);
  });

  test('it list modifiedPages when changes are made in portal designer page', async function(assert) {
    await render(hbs`<PortalDesigner::VersionOptions::Publish
      @isVisible={{true}}
      @togglePublishModal={{false}}
    />`);
    assert.dom('.edited-pages-desc').exists();
    assert.equal(VersionOptions.editedPagesTitle, this.intl.t("portal_designer.edited_pages_title"), 'Edited Pages title rendered');
    assert.equal(VersionOptions.modifiedPages, this.intl.t('portal_designer.portal_home'), 'Lists modifiedPages in the model');
  });

  test('disable publishButton when confirmMigrationCheckbox is unchecked', async function(assert){
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = true;
    await render(hbs`<PortalDesigner::VersionOptions::Publish
      @isVisible={{true}}
      @togglePublishModal={{false}}
    />`);
    assert.equal(VersionOptions.publishModal.confirmMigrationChecked, false)
    assert.equal(VersionOptions.publishModal.publishButtonDisabled, true)
  });

  test('enable publishButton when confirmMigrationCheckbox is checked', async function(assert){
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = true;
    await render(hbs`<PortalDesigner::VersionOptions::Publish
      @isVisible={{true}}
      @togglePublishModal={{false}}
    />`);
    await VersionOptions.publishModal.confirmMigrationClick();
    assert.equal(VersionOptions.publishModal.confirmMigrationChecked, true)
    assert.equal(VersionOptions.publishModal.publishButtonDisabled, false)
  });

  test('on publish confirmation, builder.publishPortal.perform and togglePublishModal are called', async function (assert) {
    assert.expect(2);
    const sinon = getSinonContext();
    const builder = this.owner.lookup('service:portal-builder');
    builder.publishPortal = { perform: sinon.stub() };
    this.togglePublishModal = sinon.stub();

    await render(hbs`<PortalDesigner::VersionOptions::Publish
      @isVisible={{true}}
      @togglePublishModal={{this.togglePublishModal}}
    />`);

    await click(PUBLISH_MODAL_SUBMIT_SELECTOR);

    assert.ok(builder.publishPortal.perform.calledOnce, 'builder.publishPortal.perform should be called on publish confirmation');
    assert.ok(this.togglePublishModal.calledOnce, 'togglePublishModal should be called on publish confirmation');
  });

  test('on clicking cancel, the modal closes', async function (assert) {
    assert.expect(2);
    this.togglePublishModal = () => {};

    await render(hbs`<PortalDesigner::VersionOptions::Publish
      @isVisible={{true}}
      @togglePublishModal={{this.togglePublishModal}}
    />`);

    assert.dom(PUBLISH_MODAL_SCOPE).exists('modal is visible before cancel');

    await click(PUBLISH_MODAL_CANCEL_SELECTOR);

    assert.dom(PUBLISH_MODAL_SCOPE).doesNotExist('modal is closed after clicking cancel');
  });

});
