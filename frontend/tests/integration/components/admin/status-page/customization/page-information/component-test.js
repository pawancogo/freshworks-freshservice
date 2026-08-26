import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import PAGE_INFORMATION, { PageInformationFooter, PageInformationConfirmationModals } from 'freshservice/tests/pages/components/admin/status-page/customization/page-information';
import { createFile } from 'freshservice/tests/lib/utils';
import { setupRouteWillChange } from 'freshservice/tests/lib/stub-router';
import { SOCIAL_LINKS, PAGE_INFORMATION_FORM_SCHEMA } from 'freshservice/constants/admin/status-page/customization/page-information';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

const socialLinkOptionsConfig = SOCIAL_LINKS.filter((link) => !(link.value === 'rss' || link.value === 'home'));

const PAGE_INFORMATION_ACCORDIONS = PAGE_INFORMATION_FORM_SCHEMA.fields.map((field) => ({
	title: field.label,
	description: field.fieldOptions.subTitle
}));

module('Integration | Component | admin/status-page/customization/page-information', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);
		const favicon = this.server.create('status-attachment');
		const logo = this.server.create('status-attachment');
		const router = this.owner.lookup('service:router');
		const statusPageMR = this.server.create('status-page', 'withSettings', { favicon, logo });
		const statusPage = await this.store.find('status-page', statusPageMR.id);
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
    <Admin::StatusPage::Customization::PageInformation
				@model={{this.statusPage}}
			/>
    <div id="status-page-customization-footer"></div>
    `);
	}

	skip('it renders', async function(assert) {
		await renderComponent();
		const accordions = PAGE_INFORMATION.form.accordions;
		const expectedAccordionsLength = PAGE_INFORMATION_ACCORDIONS.length;
		assert.expect(2 * expectedAccordionsLength + 12);
		assert.equal(accordions.length, expectedAccordionsLength);
		accordions.forEach((accordion, index) => {
			assert.equal(accordion.header.title.text, t(PAGE_INFORMATION_ACCORDIONS[index].title));
			assert.equal(accordion.header.description.text, t(PAGE_INFORMATION_ACCORDIONS[index].description));
		});

		const firstAccordion = accordions[0];
		assert.ok(firstAccordion.isExpanded.isPresent, 'first accordion is in expand state by default');

		//basic section
		assert.ok(PAGE_INFORMATION.form.statusPageTitle.label.text.includes(t('fs.status_page.customization.name.label')), 'renders status page name label');
		assert.equal(PAGE_INFORMATION.form.statusPageTitle.input.value, this.statusPage.name, 'renders status page name');

		assert.equal(PAGE_INFORMATION.form.descriptionBtn.text, t('fs.status_page.customization.add_description.text'), 'renders description button');
		assert.notOk(PAGE_INFORMATION.form.statusPageDescription.isPresent, 'hides description field');
		await PAGE_INFORMATION.form.descriptionBtn.click();
		assert.ok(PAGE_INFORMATION.form.statusPageDescription.isPresent, 'renders description field');
		assert.equal(PAGE_INFORMATION.form.statusPageDescription.label.text, t('fs.status_page.customization.add_description.label'), 'renders description label');

		assert.equal(PAGE_INFORMATION.form.showPageTitle.input.checked, this.statusPage.get('settings.show_title'));
		assert.equal(PAGE_INFORMATION.form.showPageTitle.title.text, t('fs.status_page.customization.basic.show_page_title.label'), 'renders show page title label');
		assert.equal(PAGE_INFORMATION.form.showPageTitle.description.text, t('fs.status_page.customization.basic.show_page_title.description'), 'renders show page title description');

		assert.ok(PageInformationFooter.saveButton.isDisabled, 'save button is disabled by default');
	});

	test('it renders support section',  async function(assert) {
		await renderComponent();
		const accordions = PAGE_INFORMATION.form.accordions;
		const supportAccordion = accordions[2];
		assert.notOk(supportAccordion.isExpanded.isPresent, 'support accordion is not in expand state by default');

		await supportAccordion.header.click();
		assert.ok(supportAccordion.isExpanded.isPresent, 'support accordion is expanded');

		assert.equal(PAGE_INFORMATION.form.supportUrl.label.text, t('fs.status_page.customization.support.set_support_url'), 'support url label is rendered');
		assert.equal(PAGE_INFORMATION.form.supportUrl.input.field.value, this.statusPage.get('settings.support.portal_url'), 'support url is rendered');
		assert.equal(PAGE_INFORMATION.form.reportAProblemUrl.label.text, t('fs.status_page.customization.support.set_report_problem_url'), 'report a problem url label is rendered');
		assert.equal(PAGE_INFORMATION.form.reportAProblemUrl.input.field.value, this.statusPage.get('settings.support.report_problem_url'), 'report a problem url is rendered');
  });

	test('it renders headers & footers section',  async function(assert) {
		await renderComponent();
		const expectedFooterLinksLength = this.statusPage.get('settings.footers').length;
		const accordions = PAGE_INFORMATION.form.accordions;
		const headerAndFooter = accordions[2];
		assert.expect(expectedFooterLinksLength * 5 + 13);
		assert.notOk(headerAndFooter.isExpanded.isPresent, 'headerAndFooter accordion is not in expand state by default');

		await headerAndFooter.header.click();
		assert.ok(headerAndFooter.isExpanded.isPresent, 'headerAndFooter accordion is expanded');

		const expectedHeaderLink = this.statusPage.get('settings.headers').firstObject;
		assert.equal(PAGE_INFORMATION.form.headerLink.labelField.label.text, t('fs.status_page.customization.header_and_footer.header_text'), 'renders header link label');
		assert.equal(PAGE_INFORMATION.form.headerLink.labelField.input.value, expectedHeaderLink.label, 'renders header link text');
		assert.equal(PAGE_INFORMATION.form.headerLink.urlField.label.text, t('fs.common.link'), 'renders header link url label');
		assert.equal(PAGE_INFORMATION.form.headerLink.urlField.input.value, expectedHeaderLink.url, 'renders header link url');

		//footer links
		const footers = PAGE_INFORMATION.form.footerLinks;
		assert.equal(footers.links.length, expectedFooterLinksLength, 'renders footers correctly');
		assert.equal(footers.addBtn.text, t('fs.status_page.customization.header_and_footer.add_footer_link'));

		const expectedFooters = this.statusPage.get('settings.footers').toArray();
		footers.links.forEach((link, index) => {
			assert.ok(link.deleteBtn.isPresent, 'delete button exists');
			const linkField = link.linkField;
			assert.equal(linkField.labelField.label.text, `${t('fs.status_page.customization.header_and_footer.footer_text')} *`, 'renders footer link label correctly');
			assert.equal(linkField.labelField.input.value, expectedFooters[index].label, 'renders footer link label correctly');
			assert.equal(linkField.urlField.label.text, `${t('fs.common.link')} *`, 'renders footer link url label correctly');
			assert.equal(linkField.urlField.input.value, expectedFooters[index].url, 'renders footer link url correctly');
		});

		// rss
		assert.equal(PAGE_INFORMATION.form.rss.title.text, t('fs.status_page.customization.header_and_footer.rss.label'), 'renders show rss title label');
		assert.equal(PAGE_INFORMATION.form.rss.description.text, t('fs.status_page.customization.header_and_footer.rss.description'), 'renders show rss title description');
		await PAGE_INFORMATION.form.rss.input.click();
		assert.ok(PAGE_INFORMATION.form.rss.input.checked, 'show rss is enabled');

		//copyright
		assert.equal(PAGE_INFORMATION.form.copyright.label.text, t('fs.status_page.customization.header_and_footer.copyright_disclaimer'), 'copyright label is rendered');
		assert.equal(PAGE_INFORMATION.form.copyright.input.value, this.statusPage.get('settings.copyright_disclaimer'), 'copyright value is rendered');
  });

	test('should be able to add social links',  async function(assert) {
		const maxSocialLinks = socialLinkOptionsConfig.length;
		await renderComponent();

		const accordions = PAGE_INFORMATION.form.accordions;
		const headerAndFooter = accordions[2];
		await headerAndFooter.header.click();

		const socialLinks = PAGE_INFORMATION.form.socialLinks;
		let socialLinksLength = socialLinks.links.length;
		const expectedSocialLinks = this.statusPage.get('settings.social_links').toArray();
		assert.equal(socialLinks.addBtn.text, t('fs.status_page.customization.header_and_footer.add_social_link'), 'add social link button is rendered');
		assert.notOk(socialLinks.addBtn.disabled, 'add social link button is enabled');
		assert.equal(socialLinks.links.length, expectedSocialLinks.length);
		//add social link
		await socialLinks.addBtn.click();

		assert.equal(socialLinks.links.length, socialLinksLength + 1, 'added a new social link');
		const newLinkField = socialLinks.links[socialLinks.links.length - 1];
		assert.ok(newLinkField.deleteBtn.isPresent, 'delete button is present');

		await newLinkField.linkField.labelField.trigger.click();
		//assert social link options
		const socialLinkOptions = newLinkField.linkField.labelField.options;
		assert.equal(socialLinkOptions.length, socialLinkOptionsConfig.length, 'social link options are rendered');
		await socialLinkOptions[1].click();
		await newLinkField.linkField.urlField.input.fillIn('test');

		assert.equal(newLinkField.linkField.labelField.label.text, t('fs.status_page.customization.header_and_footer.social_platform'), 'social link label is rendered');
		assert.equal(newLinkField.linkField.urlField.label.text, `${t('fs.common.link')} *`, 'social link label is rendered');
		assert.equal(newLinkField.linkField.labelField.selectedItem.text, socialLinkOptionsConfig[1].label, 'social link is selected');

		//delete link
		socialLinksLength = socialLinks.links.length;
		await newLinkField.deleteBtn.click();
		assert.equal(socialLinks.links.length, socialLinksLength - 1, 'deleted a social link');
		//add max social links
		while(!socialLinks.addBtn.disabled) {
			await socialLinks.addBtn.click();
		}
		assert.equal(socialLinks.links.length, maxSocialLinks, 'added all social links');
  });

	test('should enable save button if any field is changed',  async function(assert) {
		await renderComponent();
    await PAGE_INFORMATION.form.statusPageTitle.input.fillIn('test');
    assert.notOk(PageInformationFooter.saveButton.isDisabled, 'Save button is enabled')
  });

	test('should save the status page', async function(assert) {
		const successFlashSpy = spyFlashMessage('success');
		await renderComponent();

		await PAGE_INFORMATION.form.statusPageTitle.input.fillIn('test');
		await PAGE_INFORMATION.form.descriptionBtn.click();
		await PAGE_INFORMATION.form.statusPageDescription.input.fillIn('description');
		await PAGE_INFORMATION.form.supportUrl.input.field.fillIn('test.com');
		await PAGE_INFORMATION.form.reportAProblemUrl.input.field.fillIn('test.com');
		await PAGE_INFORMATION.form.copyright.input.fillIn('copyright');
		await PageInformationFooter.saveButton.click();
		assert.ok(successFlashSpy.calledOnce);
	});

	test('it should validate validations on click of save', async function(assert) {
		await renderComponent();

		await PAGE_INFORMATION.form.statusPageTitle.input.fillIn('');
		await PageInformationFooter.saveButton.click();
		assert.ok(PAGE_INFORMATION.form.statusPageTitle.error.isVisible, 'Status page title cannot be blank');
	});


	test('should validate custom domain length on save', async function (assert) {
		await renderComponent();

		// Fill in the title just to enable the save button
		await PAGE_INFORMATION.form.statusPageTitle.input.fillIn('Sample title');
		await PageInformationFooter.saveButton.click();

		// Enable the custom domain field
		await PAGE_INFORMATION.form.customDomainRadioOption.input.click();

		// Enter an invalid custom domain
		// Custom URL input is a first element.
		await PAGE_INFORMATION.form.customDomains[0].input.field.fillIn(
			'site.solutions'
		);
		assert.strictEqual(
			PAGE_INFORMATION.form.customDomains[0].error.text,
			'This field must be a valid url',
			'Shows error for invalid domain format'
		);

		// Enter a valid custom domain
		// Max length is 8 character.
		await PAGE_INFORMATION.form.customDomains[0].input.field.fillIn(
			'site.solution'
		);
		assert.strictEqual(
			PAGE_INFORMATION.form.customDomains[0].error.text,
			'',
			'No error shown for valid domain format'
		);
	});

	test('error when updating the status page', async function(assert) {
		const dangerFlashSpy = spyFlashMessage('danger');
		await renderComponent();
		await PAGE_INFORMATION.form.statusPageTitle.input.fillIn('test');
		await PAGE_INFORMATION.form.favicon.removeFile.click();
		this.server.updateError = true;
		await PageInformationFooter.saveButton.click();
		assert.ok(dangerFlashSpy.calledOnce);
	});

	test('should open cancel confirmation dialog', async function(assert) {
		assert.expect(1);
		await renderComponent();
		await PAGE_INFORMATION.form.statusPageTitle.input.fillIn('test');

		setupRouteWillChange(this.router, 'admin.status-pages.show.customization');

		await PageInformationFooter.cancelButton.click();
		await settled();

		await PageInformationConfirmationModals.discardChanges.click();
		assert.ok(this.router.transitionTo.calledWithMatch('admin.status-pages.show.manage-config'), 'Redirected to manage config page');
	});

	module('renders favicon and logo fields', function() {
		test('should not create status attachment if there is an invalid image type is uploaded', async function(assert) {
			await renderComponent();
			let file = createFile("sample.svg", 2*1024, 'image/svg'); // Generating file

			await PAGE_INFORMATION.form.addAttachment(file);
			await settled();
			assert.equal(PAGE_INFORMATION.form.favicon.error.text, t('fs.validation.invalid_image_format'));
		});

		test('should be able to upload the image', async function(assert) {
			const fileName = 'sample1.png';
			let file = createFile(fileName, 2*1024, 'image/png'); // Generating file

			await renderComponent();
			await PAGE_INFORMATION.form.addAttachment(file);
			await settled();
			assert.equal(this.statusPage.get('favicon.contentFileName'), fileName);
		});

		test('when attachment api gives error', async function(assert) {
			this.server.networkError = true;

			let file = createFile("sample.png", 2*1024, 'image/png'); // Generating file
			await renderComponent();
			await PAGE_INFORMATION.form.addAttachment(file);
			await settled();
			assert.equal(PAGE_INFORMATION.form.favicon.error.text, t('fs.validation.upload_error'));
	});

		test('should be able to remove the file', async function(assert) {
			await renderComponent();
			await PAGE_INFORMATION.form.favicon.removeFile.click();
			assert.equal(this.statusPage.get('favicon.content'), null);
		});
	});

});


