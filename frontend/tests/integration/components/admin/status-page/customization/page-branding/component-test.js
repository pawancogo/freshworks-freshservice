import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import PAGE_BRANDING from 'freshservice/tests/pages/components/admin/status-page/customization/page-branding';
import Customization from 'freshservice/tests/pages/components/admin/status-page/customization';
import PREVIEW from 'freshservice/tests/pages/components/admin/status-page/preview';
import { getCssVariable } from 'freshservice/tests/helpers/dom-helper';
import StatusPageUtils from 'freshservice/utils/status-page';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';
const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module('Integration | Component | admin/status-page/customization/page-branding', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.intl = this.owner.lookup('service:intl');
		stubCurrentAccount(STUB_ACCOUNT);

		const sinon = getSinonContext();

		const ROUTER_STUB  = {
			currentRoute: {
				name: 'admin.status-pages.show.customization.page-branding',
			}
		};
		this.server.create('status-page', 'withSettings', 'withComponents');
		const statusPages = await this.store.findAll('status-page');
		//eslint-disable-next-line
		const router = this.owner.lookup('router:main');
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();

		const serviceRouter = this.owner.lookup('service:router');
		sinon.stub(serviceRouter, 'transitionTo').callsFake(() => {});

		setProperties(this, {
			router,
			serviceRouter,
			sinon,
			successFlash : spyFlashMessage('success'),
			dangerFlash : spyFlashMessage('danger'),
			statusPage: statusPages.firstObject
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
    <Admin::StatusPage::Customization
				@model={{this.statusPage}}
		/>
    <Admin::StatusPage::Customization::PageBranding
				@model={{this.statusPage}}
			/>
    <div id="status-page-customization-footer"></div>
    `);
	}

  test('it renders the page branding form with proper fields and save and cancel button', async function(assert) {
		await renderComponent();
		assert.equal(PAGE_BRANDING.content.title.text, t('fs.status_page.customization.page_branding.color_and_fonts'), 'Page title is shown successfully');
    assert.equal(PAGE_BRANDING.content.form.fieldsCount, 17, 'Totally 17 branding fields has been rendered successfully');
    assert.equal(PAGE_BRANDING.content.form.bodyBgColor.input.value, '#FFFFFF', 'Color fields with #FFFFFF hex value has been rendered successfully');
    assert.equal(PAGE_BRANDING.content.form.headingFont.selectedItem.text, 'System Font Stack', 'Font dropdown with System Font Stack value has been rendered successfully');
    assert.equal(PAGE_BRANDING.footer.submit.text, t('fs.form.button.apply_changes'), 'Save button is rendered successfully');
    assert.equal(PAGE_BRANDING.footer.cancel.text, t('fs.common.cancel'), 'Cancel button is rendered successfully');
	});

  test('should update the color and font fields and check preview is updated', async function(assert) {
		await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
    await PAGE_BRANDING.content.form.linkColor.colorPicker.fillIn('#aaaaaa');
    await PAGE_BRANDING.content.form.headingFont.dropdown.click();
    await PAGE_BRANDING.content.form.headingFont.firstOption.click();
		assert.equal(getCssVariable(PREVIEW.style, '--statuspage-body-bg-color'), '#323232', 'Body background color #323232 is applied in preview pane');
		assert.equal(getCssVariable(PREVIEW.style, '--statuspage-link-color'), '#aaaaaa', 'Link color #aaaaaa is applied in preview pane');
    assert.equal(getCssVariable(PREVIEW.style, '--statuspage-heading-font'), 'Helvetica Neue', 'Heading font "Helvetica Neue" is applied successfully in preview');
    await PAGE_BRANDING.content.form.headingFont.dropdown.click();
    await PAGE_BRANDING.content.form.headingFont.systemFontOption.click();
    assert.equal(getCssVariable(PREVIEW.style, '--statuspage-heading-font'), '-apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif', 'Heading font "System Font" is applied successfully in preview');
  });

  test('should show validation error if invalid color value is given', async function(assert) {
		await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('rrrr');
    await PAGE_BRANDING.content.form.linkColor.input.fillIn('ssss');
    await PAGE_BRANDING.footer.submit.click();
		assert.ok(PAGE_BRANDING.content.form.bodyBgColor.error.isPresent, 'Validation error is thrown for body background color');
		assert.ok(PAGE_BRANDING.content.form.linkColor.error.isPresent, 'Validation error is thrown for link color');
  });

  test('should save the color and font fields if the form is valid', async function(assert) {
		await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
    await PAGE_BRANDING.content.form.linkColor.colorPicker.fillIn('#aaaaaa');
    await PAGE_BRANDING.content.form.headingFont.dropdown.click();
    await PAGE_BRANDING.content.form.headingFont.firstOption.click();
    await PAGE_BRANDING.footer.submit.click();
    assert.ok(this.successFlash.calledWith(t('fs.status_page.update_success')), "Page branding values saved successfully");
  });

  test('Confirm discard popup should opens if we click cancel after changing the color and font fields', async function(assert) {
    this.sinon.stub(StatusPageUtils, 'hasStatusPageAccess');
    setupRouteWillChange(this.serviceRouter, 'admin.status-pages.show.customization.page-branding');
    await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
    await PAGE_BRANDING.footer.cancel.click();
    assert.equal(PAGE_BRANDING.discardPopup.title.text, t('fs.status_page.discard_changes'), "Discard popup opens successfully when we click cancel after change");
    this.serviceRouter.transitionTo.resetHistory();
    await PAGE_BRANDING.discardPopup.footer.submit.click();
    assert.ok(this.serviceRouter.transitionTo.calledOnce, "Navigated to status page index by rollbacking the changes");
  });

  test('Cancel discard popup should opens if we click cancel after changing the color and font fields', async function(assert) {
    setupRouteWillChange(this.serviceRouter, 'admin.status-pages.show.customization.page-branding');
    await renderComponent();
    await PAGE_BRANDING.content.form.buttonBgColor.input.fillIn('rrr');
    await PAGE_BRANDING.content.form.buttonBgColor.input.fillIn('#333');
    await PAGE_BRANDING.footer.cancel.click();
    assert.equal(PAGE_BRANDING.discardPopup.title.text, t('fs.status_page.discard_changes'), "Discard popup opens successfully when we click cancel after change");
    this.serviceRouter.transitionTo.resetHistory();
    await PAGE_BRANDING.discardPopup.footer.cancel.click();
    assert.ok(this.serviceRouter.transitionTo.notCalled, "Stayed in page branding page after clicking cancel");
  });

  test('should handle BE errors with listed 422 errors', async function(assert) {
    this.server.put('/api/_/status/pages/:id', () => {
      return {
        errors: []
      }
    }, 422);
		this.sinon.stub(this.intl, 'exists').returns(true);
		await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
    await PREVIEW.previewHeader.supportDropdown.trigger.click();
		await PAGE_BRANDING.footer.submit.click();
    assert.ok(this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')), "Error is been handled without Be errors");
    this.server.put('/api/_/status/pages/:id', () => {
      return {
        errors: [
          {
            field: 'domain',
            code: 'taken'
          }
        ]
      }
    }, 422);
    await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
		await PAGE_BRANDING.footer.submit.click();
    assert.ok(this.dangerFlash.calledWith(null, {
      messages: [
        {
          text: t('fs.status_page.errors.domain.taken')
        }
      ]
    }), "Error domain is already taken");
    this.server.put('/api/_/status/pages/:id', () => {
      return {
        errors: [
          {
            field: 'phone_number',
            code: 'invalid_phone_number'
          }
        ]
      }
    }, 422);
    await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
		await PAGE_BRANDING.footer.submit.click();
    assert.ok(this.dangerFlash.calledWith(null, {
      messages: [
        {
          text: t('fs.errors.invalid_field', {
            field: 'phone_number'
          })
        }
      ]
    }), "Error phone number is not valid");
	});

  test('should show discard popup by switching tab to page information after making changes and discard', async function(assert) {
		await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
    await Customization.tabs.pageBrandingTab.click();
    assert.equal(PAGE_BRANDING.discardPopup.title.text, t('fs.status_page.discard_changes'), "Discard popup opens successfully when we click page branding tab");
    this.serviceRouter.transitionTo.resetHistory();
    await PAGE_BRANDING.discardPopup.footer.submit.click();
		assert.ok(this.serviceRouter.transitionTo.calledOnce, "Navigated to page-information tab by not saving changes");
	});

  test('should show discard popup by switching tab to page information after making changes and cancel', async function(assert) {
		this.sinon.stub(StatusPageUtils, 'hasStatusPageAccess');
		await renderComponent();
    await PAGE_BRANDING.content.form.bodyBgColor.input.fillIn('#323232');
    await Customization.tabs.pageBrandingTab.click();
    assert.equal(PAGE_BRANDING.discardPopup.title.text, t('fs.status_page.discard_changes'), "Discard popup opens successfully when we click page branding tab");
    await PAGE_BRANDING.discardPopup.footer.cancel.click();
		assert.ok(StatusPageUtils.hasStatusPageAccess.notCalled, "Tab switching is aborted");
	});
});


