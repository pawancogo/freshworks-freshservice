import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import VersionOptions from 'freshservice/tests/pages/components/portal-designer/version-options';

const UNSAVED_CHANGES = {content: { pages: {}, template: { preferences: { } }, portal: {}, translations: {} } };

const MOCK_MODEL = {
  hasError: false,
  modifiedPages: [],
  draft: false,
  publishAllowed: false,
  previewUrl: '/support/preview',
  portal_id: 1,
  tryItOut: false,
  preview(){
    return Promise.resolve('/support/preview');
  }
};

const MOCK_MODEL_SHOW_TAB_UI = Object.assign({}, MOCK_MODEL, {
  published_by: { id: 1, name: 'Test User' },
  mainPortal: false
});

const BUILDER_SERVICE_STUB = Service.extend({
  currentModel: MOCK_MODEL
});

// Selectors for showTabUI branch (cancel, delete, publish button that calls openReviewSlider)
const CANCEL_BUTTON_SELECTOR = '[data-test-id="version-options-cancel"]';
const PUBLISH_BUTTON_SHOW_TAB_UI_SELECTOR = '[data-test-id="version-options-publish"]';

module('Integration | Component | portal-designer/version-options', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(async function () {
    this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
    this.set('model', MOCK_MODEL);
    this.set('page','home-page-designer');
    this.set('sinon', getSinonContext());
  });

  test('it renders version-options', async function(assert) {
    await render(hbs`<PortalDesigner::VersionOptions @model={{this.model}}/>`);
    assert.ok(VersionOptions.exists);
    assert.ok(VersionOptions.previewButtonExists);
    assert.ok(VersionOptions.saveButtonExists);
    assert.ok(VersionOptions.publishButtonExists);
  });

  test('when draft is false both save and publish button will be disabled', async function(assert) {
    await render(hbs`<PortalDesigner::VersionOptions @model={{this.model}}/>`);
    assert.ok(VersionOptions.publishButtonDisabled);
    assert.ok(VersionOptions.saveButtonDisabled);
  });

  test('when draft is true save button will be enabled and publish button will be disabled', async function(assert) {
    let builder = this.owner.lookup('service:portal-builder');
    builder.unsavedChanges = UNSAVED_CHANGES;
    this.set('model', { hasError: false, publishAllowed: false});
    await render(hbs`<PortalDesigner::VersionOptions @model={{this.model}}/>`);
    assert.ok(VersionOptions.publishButtonDisabled);
    assert.notOk(VersionOptions.saveButtonDisabled);
  });

  test('when draft is saved publish button will be enabled and save button will be disabled', async function(assert) {
    this.set('model', {hasError: false, publishAllowed: true});
    await render(hbs`<PortalDesigner::VersionOptions @model={{this.model}}/>`);
    assert.notOk(VersionOptions.publishButtonDisabled);
    assert.ok(VersionOptions.saveButtonDisabled);
  });

  test('when preview is click it redirects to support/preview', async function(assert) {
    const windowStub = this.sinon.stub(window, 'open');
    await render(hbs`<PortalDesigner::VersionOptions @model={{this.model}}/>`);
    await VersionOptions.previewButtonClick().then(() => {
      assert.ok(windowStub.calledWithMatch('support/preview'));
    });
    windowStub.restore();
  });

  test('on publish button click (showTabUI), builder.openReviewSlider is called', async function (assert) {
    assert.expect(1);
    this.set('model', MOCK_MODEL_SHOW_TAB_UI);
    const builder = this.owner.lookup('service:portal-builder');
    builder.currentModel = MOCK_MODEL_SHOW_TAB_UI;
    builder.openReviewSlider = this.sinon.stub();

    await render(hbs`<PortalDesigner::VersionOptions
      @model={{this.model}}
      @showTabUI={{true}}
      @activeTab={{'customiser'}}
      @page={{'home-page-designer'}}
    />`);
    
    window.versionOptionsInstance.portalSettingsIsDirty = true;

    await click(PUBLISH_BUTTON_SHOW_TAB_UI_SELECTOR);

    assert.ok(builder.openReviewSlider.calledOnce, 'builder.openReviewSlider should be called when publish button is clicked');
  });

  test('on clicking cancel (showTabUI), router.transitionTo admin.portals.index is called', async function (assert) {
    assert.expect(1);
    this.set('model', MOCK_MODEL_SHOW_TAB_UI);
    const router = this.owner.lookup('service:router');
    const transitionToStub = this.sinon.stub(router, 'transitionTo');

    await render(hbs`<PortalDesigner::VersionOptions
      @model={{this.model}}
      @showTabUI={{true}}
      @activeTab={{'customiser'}}
      @page={{'home-page-designer'}}
    />`);

    await click(CANCEL_BUTTON_SELECTOR);

    assert.ok(
      transitionToStub.calledWith('admin.portals.index'),
      'router.transitionTo(admin.portals.index) should be called on cancel'
    );
  });

  test('on clicking delete (showTabUI), builder.deletePortalSettings is called', async function (assert) {
    assert.expect(1);
    this.set('model', MOCK_MODEL_SHOW_TAB_UI);
    const builder = this.owner.lookup('service:portal-builder');
    builder.currentModel = MOCK_MODEL_SHOW_TAB_UI;
    builder.deletePortalSettings = this.sinon.stub();

    await render(hbs`<PortalDesigner::VersionOptions
      @model={{this.model}}
      @showTabUI={{true}}
      @activeTab={{'customiser'}}
      @page={{'home-page-designer'}}
    />`);

    await click('.bulk-action-btn'); // open more-dots dropdown (Delete)
    await click('[data-test-id="version-options-delete"]'); // click Delete item

    assert.ok(
      builder.deletePortalSettings.calledOnce,
      'builder.deletePortalSettings should be called when delete is clicked'
    );
  });

  test('publish dropdown closes after clicking publish-settings', async function (assert) {
    assert.expect(1);
    this.set('model', MOCK_MODEL_SHOW_TAB_UI);
    const builder = this.owner.lookup('service:portal-builder');
    builder.currentModel = MOCK_MODEL_SHOW_TAB_UI;
    builder.openReviewSlider = this.sinon.stub();

    await render(hbs`<PortalDesigner::VersionOptions
      @model={{this.model}}
      @showTabUI={{true}}
      @activeTab={{'customiser'}}
      @page={{'home-page-designer'}}
    />`);

    
    window.versionOptionsInstance.portalSettingsIsDirty = true;

    await click('[data-test-id="version-options-publish-dropdown-trigger"]');
    await click('[data-test-id="publish-settings-dropdown-item"]');

    assert.dom('[data-test-id="version-options-publish-dropdown-content"]').doesNotExist(
      'version-options-publish-dropdown-content is hidden after selecting publish settings'
    );
  });
});
