import { defaultCustomTranslations } from "freshservice/tests/data/custom-translations";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { set } from '@ember/object';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { dynamicImportMirror } from 'freshservice/utils/portal-designer';
import PORTAL_VERSION from 'freshservice/mirage/fixtures/portal-version';
import { mountReactComponentForSelector } from 'freshservice/tests/lib/react-mfe-test-utils';

const MOCK_MODEL = { portalId: 1, page: 'home-page-designer', isDesignerPage: true, }

const ESM_TEST_ACCOUNT = {
	subscription: {
		subscription_plan: 'Enterprise'
    },
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
};

module('Integration | Component | portal-designer/layout', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function(){
    const builder = this.owner.lookup('service:portal-builder');
    builder.updateASTs = function(){
      //do nothing
    }
		this.intl = this.owner.lookup("service:intl");
    let translationService = this.owner.lookup('service:portal-designer-translations');
    translationService.set('placeholderModalStatus', ()=>false);
    translationService.set('primaryLanguage', {code:'en', name:'English'});
    stubCurrentAccount({
      customTranslations: defaultCustomTranslations,
			...ESM_TEST_ACCOUNT,
			features: ["msp_plugin"],
			temp_features: ["mee_multiple_portals_erm"],
			hasOrIsOldSandboxAccount: false
    });
    set(this, 'store', this.owner.lookup('service:store'));
    set(this, 'intl', this.owner.lookup('service:intl'));
    set(this, 'router', this.owner.lookup('service:router'));
    set(this, 'flashMessages', this.owner.lookup('service:flashMessages'));
    set(this, 'portalDesignerTranslations', this.owner.lookup('service:portal-designer-translations'));
		await dynamicImportMirror();
    this.set('model', MOCK_MODEL);
  })

  test('it renders the layout component correctly', async function (assert) {
    // Set up the initial state and dependencies

    await render(hbs`
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);
    // Assert the rendered output
    assert.dom('.designer-page').exists();
    assert.dom('.page_layout__title-bar').exists();
    assert.dom('.page-switcher').exists();
    assert.dom('.main').exists();
    assert.dom('.loader-container').exists();
    assert.dom('.ast-error').doesNotExist();
    assert.dom('.code-editor').doesNotExist();
    assert.dom('.preview-frame').doesNotExist();
  });

	test('it renders the layout component correctly for Non Flag case', async function (assert) {
		// Set up the initial state and dependencies
		stubCurrentAccount({
			customTranslations: defaultCustomTranslations,
			...ESM_TEST_ACCOUNT
		})
		await render(hbs`
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);
		// Assert the rendered output
		assert.dom('.designer-page').exists();
		assert.dom('.page_layout__title-bar').exists();
		assert.dom('.page-switcher').exists();
		assert.dom('.main').exists();
		assert.dom('.loader-container').exists();
		assert.dom('.ast-error').doesNotExist();
		assert.dom('.code-editor').doesNotExist();
		assert.dom('.preview-frame').doesNotExist();
	});

	test('it renders the layout component correctly for ESM', async function (assert) {
		// Set up the initial state and dependencies
		stubCurrentAccount({
			customTranslations: defaultCustomTranslations,
			...ESM_TEST_ACCOUNT,
			temp_features: ["mee_multiple_portals_erm"]
		})
		await render(hbs`
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);
		// Assert the rendered output
		assert.dom('.designer-page').exists();
		assert.dom('.page_layout__title-bar').exists();
		assert.dom('.page-switcher').exists();
		assert.dom('.main').exists();
		assert.dom('.loader-container').exists();
		assert.dom('.ast-error').doesNotExist();
		assert.dom('.code-editor').doesNotExist();
		assert.dom('.preview-frame').doesNotExist();
	});

	test('it renders the layout component correctly with ERM flag', async function (assert) {
		// Set up the initial state and dependencies
		const builder = this.owner.lookup('service:portal-builder');
		builder.model = this.store.createRecord('portal_version', PORTAL_VERSION);
		builder.model.portal.main_portal = false;
		await render(hbs`
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);
		// Assert the rendered output
		assert.dom('.designer-page').exists();
		assert.dom('.page_layout__title-bar').exists();
		assert.dom('.page-switcher').exists();
		assert.dom('.main').exists();
		assert.dom('.loader-container').exists();
		assert.dom('.ast-error').doesNotExist();
		assert.dom('.code-editor').doesNotExist();
		assert.dom('.preview-frame').doesNotExist();
	});

	test('it renders the layout component correctly with MSP', async function (assert) {
		// Set up the initial state and dependencies
		await render(hbs`
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);
		// Assert the MSP breadcrumb
		assert.dom('.ember-breadcrumbs').hasAnyText('portals');
	});


  test('it shows default sidebar for no code portal', async function (assert) {

    await render(hbs`
      {{page-title (t "portal_designer.page_title")}}
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);

    assert.dom('.page-sidebar').exists();
  });

  test('it hides sidebar when astError is true', async function (assert) {
    const builder = this.owner.lookup('service:portal-builder');
    builder.model = this.store.createRecord('portal_version', PORTAL_VERSION);
    builder.astError = true;
    builder.resetastErrror = function(){
      builder.astError = false
    }

    await render(hbs`
      {{page-title (t "portal_designer.page_title")}}
      <PortalDesigner::Layout @portalId={{model.portalId}} @page={{model.page}} @isDesignerPage={{model.isDesignerPage}} />
    `);

    assert.dom('.page-sidebar').doesNotExist();
  });

  test('when showTabUI is true it renders the new TopBar', async function (assert) {
		assert.expect(1);
    const builder = this.owner.lookup('service:portal-builder');
    builder.model = this.store.createRecord('portal_version', PORTAL_VERSION);
    builder.model.portal.main_portal = false;

    await render(hbs`
      <PortalDesigner::Layout
        @portalId={{model.portalId}}
        @page={{model.page}}
        @isDesignerPage={{model.isDesignerPage}}
        @showTabUI={{true}}
      />
    `);

    assert.dom('[data-test-id="portal-designer-topbar-new"]').exists('new TopBar is rendered');
  });

  test('designer is hidden when settings tab is chosen', async function (assert) {
    assert.expect(2);
    const builder = this.owner.lookup('service:portal-builder');
    builder.model = this.store.createRecord('portal_version', PORTAL_VERSION);
    builder.model.portal.main_portal = false;

    await render(hbs`
      <PortalDesigner::Layout
        @portalId={{model.portalId}}
        @page={{model.page}}
        @isDesignerPage={{model.isDesignerPage}}
        @showTabUI={{true}}
      />
    `);

    assert.dom('[data-test-id="portal-designer-main-content"]').isVisible('main content is visible before switching to settings tab');

    await click('#portal-settings-tab');

    assert.dom('[data-test-id="portal-designer-main-content"]').isNotVisible('PortalDesigner main content is hidden when settings tab is chosen');
  });

  test('eventLifecycleCallback - test - eventLifecycleCallback sets builder.messagePort and calls listenToMessages when componentMounted is received', async function (assert) {
    assert.expect(3);
    const SELECTOR_ID = 'portal-settings-tab-contents';
    const builder = this.owner.lookup('service:portal-builder');
    builder.model = this.store.createRecord('portal_version', PORTAL_VERSION);
    builder.model.portal.main_portal = false;

    const originalListenToMessages = builder.listenToMessages.bind(builder);
    builder.listenToMessages = function () {
      originalListenToMessages();
      assert.ok(true, 'eventLifecycleCallback called builder.listenToMessages');
    };

    await render(hbs`
      <PortalDesigner::Layout
        @portalId={{model.portalId}}
        @page={{model.page}}
        @isDesignerPage={{model.isDesignerPage}}
        @showTabUI={{true}}
      />
    `);

    assert.ok(document.getElementById(SELECTOR_ID), `#${SELECTOR_ID} exists (from RenderReactComponent)`);

    await mountReactComponentForSelector(SELECTOR_ID);
    await settled();

    assert.ok(builder.messagePort, 'eventLifecycleCallback set builder.messagePort');
  });
});
