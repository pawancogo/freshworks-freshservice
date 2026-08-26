import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { create } from "ember-cli-page-object";
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import Advanced from 'freshservice/tests/pages/components/admin/status-page/customization/advanced';
import AdvancedFooter, { cancelPopup } from 'freshservice/tests/pages/components/admin/status-page/customization/footer';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';


const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

const ADVANCED_ACCORDIONS = [
	{
		title: 'fs.status_page.customization.advanced.display.title',
		description: 'fs.status_page.customization.advanced.display.description'
	},
	{
		title: 'fs.status_page.customization.advanced.seo.title',
		description: 'fs.status_page.customization.advanced.seo.description'
	},
	{
		title: 'fs.status_page.customization.advanced.google_analytics.title',
		description: 'fs.status_page.customization.advanced.google_analytics.description'
	},
];

const ADVANCED_FOOTER = create(AdvancedFooter);
const CANCEL_POPUP = create(cancelPopup);

module('Integration | Component | admin/status-page/customization/advanced', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);
		const favicon = this.server.create('status-attachment');
		const logo = this.server.create('status-attachment');
		const router = this.owner.lookup('service:router');
		const statusPageMR = this.server.create('status-page', 'withSettings', 'withLogo', { favicon, logo });
		const statusPage = await this.store.find('status-page', statusPageMR.id);
		statusPage.set('settings.custom_domain_settings', {});
		const sinon = getSinonContext();
		sinon.stub(router, 'transitionTo').callsFake(() => {});
		setProperties(this, {
			statusPage,
			sinon,
			router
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
			<Admin::StatusPage::Customization::Advanced
					@model={{this.statusPage}}
				/>
			<div id="status-page-customization-footer"></div>
    `);
	}

  test('it renders', async function(assert) {
    await renderComponent();
		const accordions = Advanced.accordions;
		const expectedAccordionsLength = ADVANCED_ACCORDIONS.length;
		assert.expect(2 * expectedAccordionsLength + 3);
		assert.equal(accordions.length, expectedAccordionsLength);
		accordions.forEach((accordion, index) => {
			assert.equal(accordion.header.title.text, t(ADVANCED_ACCORDIONS[index].title));
			assert.equal(accordion.header.description.text, t(ADVANCED_ACCORDIONS[index].description));
		});

		const firstAccordion = accordions[0];
		assert.ok(firstAccordion.isExpanded.isPresent, 'first accordion is in expand state by default');

		assert.ok(ADVANCED_FOOTER.saveButton.isDisabled, 'save button is disabled by default');
  });

	test('it renders basic section', async function(assert) {
		await renderComponent();

		assert.ok(Advanced.topStatusMessage.label.text.includes(t('fs.status_page.customization.advanced.display.operational_message')), 'renders top status message field');
		assert.equal(Advanced.topStatusMessage.input.value, this.statusPage.get('settings.top_status_message'), 'renders top status message input field with value');

		//input value
		await Advanced.topStatusMessage.input.fillIn('test');

		// save button is enabled
		assert.notOk(ADVANCED_FOOTER.saveButton.isDisabled, 'save button is enabled');

		//renders error message
		await Advanced.topStatusMessage.input.fillIn('');
		await ADVANCED_FOOTER.saveButton.click();

		assert.equal(Advanced.topStatusMessage.error.text, "This field can't be blank", 'renders error message');
	});

	test('it renders SEO section', async function(assert) {
		await renderComponent();
		const seoAccordion = Advanced.accordions[1];

		assert.ok(seoAccordion.isExpanded.isHidden, 'renders seo accordion in closed state');

		//expand seo accordion
		await seoAccordion.header.click();
		assert.ok(seoAccordion.isExpanded.isPresent, 'expands seo accordion');

		assert.equal(Advanced.seoSwitch.title.text, t('fs.status_page.customization.advanced.seo.allow_search_engines'), 'renders seo title');
		assert.equal(Advanced.seoSwitch.description.text, t('fs.status_page.customization.basic.show_page_title.description'), 'renders seo description');
		assert.equal(Advanced.seoSwitch.note.text, `${t('fs.common.note')} : ${t('fs.status_page.customization.basic.show_page_title.note')}`, 'renders seo note');
		assert.ok(Advanced.seoSwitch.input.checked, 'renders seo switch with correct state');

		// meta title
		assert.equal(Advanced.metaTitle.label.text, t('fs.status_page.customization.advanced.seo.meta_title'), 'renders seo meta title');
		assert.equal(Advanced.metaTitle.input.value, this.statusPage.get('settings.seo_meta.title'), 'renders seo meta title');
		assert.equal(Advanced.metaTitle.hint.text, t('fs.status_page.customization.advanced.seo.recommended_characters'), 'renders seo meta title hint');

		//meta keywords
		assert.equal(Advanced.metaKeywords.label.text, t('fs.status_page.customization.advanced.seo.meta_keywords'), 'renders seo meta keywords label');
		assert.equal(Advanced.metaKeywords.input.value, this.statusPage.get('settings.seo_meta.keywords'), 'renders seo meta keywords');
		assert.equal(Advanced.metaKeywords.hint.text, t('fs.status_page.customization.advanced.seo.recommended_keywords'), 'renders seo meta keywords hint');

		//meta description
		assert.equal(Advanced.metaDescription.label.text, t('fs.status_page.customization.advanced.seo.meta_description'), 'renders seo meta description label');
		assert.equal(Advanced.metaDescription.input.value, this.statusPage.get('settings.seo_meta.description'), 'renders seo meta description');
		assert.equal(Advanced.metaDescription.hint.text, t('fs.status_page.customization.advanced.seo.recommended_description_length'), 'renders seo meta description hint');

		// disable seo switch
		await Advanced.seoSwitch.input.click();
		assert.notOk(Advanced.seoSwitch.input.checked, 'SEO switch is disabled');
		assert.ok(Advanced.metaTitle.input.isHidden, 'hides meta title field');
		assert.ok(Advanced.metaDescription.input.isHidden, 'hides meta description field');
		assert.ok(Advanced.metaKeywords.input.isHidden, 'hides meta keywords field');

		assert.equal(this.statusPage.get('settings.seo_meta.title'), '', 'clears meta title value');
		assert.equal(this.statusPage.get('settings.seo_meta.keywords'), '','clears meta description value');
		assert.equal(this.statusPage.get('settings.seo_meta.description'), '', 'clears meta keywords value');

	});

	test('it renders Google Analytics section', async function(assert) {
		await renderComponent();
		const GAAccordion = Advanced.accordions[2];

		assert.ok(GAAccordion.isExpanded.isHidden, 'renders Google Analytics accordion in closed state');

		//expand seo accordion
		await GAAccordion.header.click();
		assert.ok(GAAccordion.isExpanded.isPresent, 'expands Google Analytics accordion');

		// google analytics
		assert.equal(Advanced.googleAnalytics.label.text, t('fs.status_page.customization.advanced.google_analytics.tracking_id'), 'renders Google Analytics title');
		assert.equal(Advanced.googleAnalytics.input.value, this.statusPage.get('settings.google_analytics_tracking_id'), 'renders google analytics tracking id');
	});

	test('should save the advanced settings of status page', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();
		await Advanced.accordions[1].header.click();
		await Advanced.accordions[2].header.click();

		await Advanced.topStatusMessage.input.fillIn('test');
		await Advanced.googleAnalytics.input.fillIn('test');
		await Advanced.metaTitle.input.fillIn('metaTitle');
		await Advanced.metaDescription.input.fillIn('metaDescription');
		await Advanced.metaKeywords.input.fillIn('metaKeywords');

		await ADVANCED_FOOTER.saveButton.click();
		assert.ok(successFlashSpy.calledOnce);
	});

	test('it should validate validations on click of save', async function(assert) {
		await renderComponent();

		await Advanced.topStatusMessage.input.fillIn('');
		await ADVANCED_FOOTER.saveButton.click();
		assert.ok(Advanced.topStatusMessage.error.isVisible, 'Error message is rendered');

	});

	test('error when updating the status page', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		await renderComponent();
		await Advanced.topStatusMessage.input.fillIn('test');
		this.server.updateError = true;
		await ADVANCED_FOOTER.saveButton.click();
		assert.ok(dangerFlashSpy.calledOnce);
	});

	test('should open cancel confirmation dialog - discard button click', async function(assert) {
		await renderComponent();
		await Advanced.topStatusMessage.input.fillIn('test');
		setupRouteWillChange(this.router, 'admin.status-pages.show.customization.advanced');
		await ADVANCED_FOOTER.cancelButton.click();
		await CANCEL_POPUP.footer.submit.click();
		assert.ok(this.router.transitionTo.calledWithMatch('admin.status-pages.show.manage-config'), 'Redirected to manage config page');
	});

	test('should open cancel confirmation dialog - cancel button click', async function(assert) {
		await renderComponent();
		await Advanced.topStatusMessage.input.fillIn('test');
		setupRouteWillChange(this.router, 'admin.status-pages.show.customization.advanced');
		await ADVANCED_FOOTER.cancelButton.click();
		this.router.transitionTo.resetHistory();
		await CANCEL_POPUP.footer.cancel.click();
		assert.notOk(CANCEL_POPUP.isVisible, 'cancel popup is closed');
		assert.notOk(this.router.transitionTo.calledWithMatch('admin.status-pages.show.manage-config'), 'Not redirected to manage config page');
	});
});
