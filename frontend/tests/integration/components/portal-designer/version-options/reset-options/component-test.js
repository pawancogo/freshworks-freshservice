import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import VersionOptions from 'freshservice/tests/pages/components/portal-designer/version-options';

const MOCK_MODEL = {
  hasError: false,
  modifiedPages: ['portal_home'],
  supportV1mspEnabled: false,
  tryItOut: false,
  supportV1: false,
  content: {}
};

const BUILDER_SERVICE_STUB = Service.extend({
  currentModel: MOCK_MODEL
});


module('Integration | Component | portal-designer/version-options/reset-options', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
    this.set('page', 'home-page-designer');
  });

  test('it renders reset model with no options when supportV1 and tryItOut are true', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = true;
    builder.currentModel.supportV1 = true;
    await render(hbs`<PortalDesigner::VersionOptions::ResetOptions
      @isVisible={{true}}
      @toggleResetModal={{false}}
      @page={{this.page}}
    />`);
    assert.equal(VersionOptions.resetModal.title, this.intl.t("portal_designer.reset_portal"), 'Reset Portal title rendered');
    assert.equal(VersionOptions.resetModal.description, this.intl.t("portal_designer.reset_to_default_confirmation"), 'Reset Portal description rendered');
    assert.equal(VersionOptions.resetModal.resetButtonDisabled, false);
    assert.notOk(VersionOptions.resetModal.resetOptionsExists);
  });

  test('it renders reset model with reset_to_initial and reset_to_default options when supportV1 is false and tryItOut is true', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = true;
    builder.currentModel.supportV1 = false;
    await render(hbs`<PortalDesigner::VersionOptions::ResetOptions
      @isVisible={{true}}
      @toggleResetModal={{false}}
      @page={{this.page}}
    />`);
    assert.equal(VersionOptions.resetModal.title, this.intl.t("portal_designer.reset_portal"), 'Reset Portal title match');
    assert.equal(VersionOptions.resetModal.resetOptions.length, 2, 'Reset Options count match');
    assert.equal(VersionOptions.resetModal.resetOptions[0].title, this.intl.t("portal_designer.reset_to_initial"), 'Reset to Initial Version title match');
    assert.equal(VersionOptions.resetModal.resetOptions[0].desc, this.intl.t("portal_designer.reset_to_initial_desc"), 'Reset to Initial Version description match');
    assert.equal(VersionOptions.resetModal.resetOptions[1].title, this.intl.t("portal_designer.reset_to_default"), 'Reset to Default Version title match');
    assert.equal(VersionOptions.resetModal.resetOptions[1].desc, this.intl.t("portal_designer.reset_to_default_no_publish"), 'Reset to Default Version description match');
  });

  test('it renders reset model with page_to_last_published, all_pages_to_last_published, reset_default_version when portal_designer is enabled', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = false;
    builder.currentModel.supportV1 = false;
    builder.currentModel.content = { pages: {}, template: { preferences: { } }, portal: {}, translations: {} };
    await render(hbs`<PortalDesigner::VersionOptions::ResetOptions
      @isVisible={{true}}
      @toggleResetModal={{false}}
      @page={{this.page}}
    />`);
    assert.equal(VersionOptions.resetModal.title, this.intl.t("portal_designer.reset_portal"), 'Reset Portal title rendered');
    assert.equal(VersionOptions.resetModal.resetOptions.length, 3, 'Reset Options count match');
    assert.equal(VersionOptions.resetModal.resetOptions[0].title, this.intl.t("portal_designer.reset_page_to_last_published"), 'Page to Last Published title match');
    assert.equal(VersionOptions.resetModal.resetOptions[0].desc, this.intl.t("portal_designer.reset_page_to_last_published_desc"), 'Page to Last Published description match');
    assert.equal(VersionOptions.resetModal.resetOptions[1].title, this.intl.t("portal_designer.reset_to_last_published"), 'All Pages to Last Published title match');
    assert.equal(VersionOptions.resetModal.resetOptions[1].desc, this.intl.t("portal_designer.reset_to_last_published_desc"), 'All Pages to Last Published description match');
    assert.equal(VersionOptions.resetModal.resetOptions[2].title, this.intl.t("portal_designer.reset_to_default"), 'Reset to Default Version title match');
    assert.equal(VersionOptions.resetModal.resetOptions[2].desc, this.intl.t("portal_designer.reset_to_default_desc"), 'Reset to Default Version description match');
  });

  test('it disables page_to_last_published and all_pages_to_last_published when tryItOut is false', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = false;
    builder.currentModel.supportV1 = false;
    builder.currentModel.content = { pages: {}, template: { preferences: { } }, portal: {}, translations: {} };
    await render(hbs`<PortalDesigner::VersionOptions::ResetOptions
      @isVisible={{true}}
      @toggleResetModal={{false}}
      @page={{this.page}}
    />`);
    assert.equal(VersionOptions.resetModal.title, this.intl.t("portal_designer.reset_portal"), 'Reset Portal title rendered');
    assert.equal(VersionOptions.resetModal.resetOptions.length, 3, 'Reset Options count match');
    assert.ok(VersionOptions.resetModal.resetOptions[0].disabled, 'Page to Last Published is disabled');
    assert.ok(VersionOptions.resetModal.resetOptions[1].disabled, 'All Pages to Last Published is disabled');
  });

  test('it disables page_to_last_published and all_pages_to_last_published when toggleResetModal is true', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    builder.currentModel.tryItOut = false;
    builder.currentModel.supportV1 = false;
    builder.currentModel.content = { pages: {}, template: { preferences: { } }, portal: {}, translations: {} };
    await render(hbs`<PortalDesigner::VersionOptions::ResetOptions
      @isVisible={{true}}
      @toggleResetModal={{true}}
      @page={{this.page}}
    />`);
    assert.equal(VersionOptions.resetModal.title, this.intl.t("portal_designer.reset_portal"), 'Reset Portal title rendered');
    assert.equal(VersionOptions.resetModal.resetOptions.length, 3, 'Reset Options count match');
    assert.ok(VersionOptions.resetModal.resetOptions[0].disabled, 'Page to Last Published is disabled');
    assert.ok(VersionOptions.resetModal.resetOptions[1].disabled, 'All Pages to Last Published is disabled');
  });
});
