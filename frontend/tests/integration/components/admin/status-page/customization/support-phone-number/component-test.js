import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import PAGE_INFORMATION from 'freshservice/tests/pages/components/admin/status-page/customization/page-information';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module('Integration | Component | admin/status-page/customization/support-phone-number', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
    this.libphonenumber = this.owner.lookup('service:libphonenumber');
		stubCurrentAccount(STUB_ACCOUNT);

		this.server.create('status-page', 'withSettings');
		const statusPages = await this.store.findAll('status-page');

    const libphonenumber = await import('libphonenumber-js');
    this.libphonenumber.libphonenumber = libphonenumber;


		setProperties(this, {
			statusPage: statusPages.firstObject
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
    <Admin::StatusPage::Customization::SupportPhoneNumber
				@model={{this.statusPage}}
		/>
    `);
	}


  test('it should render phone number with ext and number', async function(assert) {
    this.statusPage.settings.support.phone_number = '+918970909090'
		await renderComponent();
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.extension.selectedItem.text, "+91", "Country code dropdown with extension +91 is rendered");
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.number.value, '8970909090', "Phone number with '8970909090' value is rendered");
	});

  test('should render phone number with empty value and updating it', async function(assert) {
    this.set('statusPage.settings.support.phone_number', '');
		await renderComponent();
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.number.value, '', "Phone number with empty value is rendered");
    await PAGE_INFORMATION.supportPhoneNumber.extension.trigger.click();
    await PAGE_INFORMATION.supportPhoneNumber.extension.firstCountryCode.click();
    await PAGE_INFORMATION.supportPhoneNumber.number.fillIn('909090');
    assert.equal(this.statusPage.settings.support.phone_number, "+247909090", "Phone number is succssfully updated");
	});

  test('should throw validation message if we give special character in phone number', async function(assert) {
		await renderComponent();
    await PAGE_INFORMATION.supportPhoneNumber.extension.trigger.click();
    await PAGE_INFORMATION.supportPhoneNumber.extension.firstCountryCode.click();
    await PAGE_INFORMATION.supportPhoneNumber.number.fillIn('909wer090');
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.error.text, t('fs.common.phone_number_validation_error.contains_special_character'), "Error is rendered once we enter special characters");
    await PAGE_INFORMATION.supportPhoneNumber.extension.clear.click();
    await PAGE_INFORMATION.supportPhoneNumber.number.fillIn('909090');
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.error.text, t('fs.common.phone_number_validation_error.country_code_required'), "Error is rendered once we remove extension code");
    await PAGE_INFORMATION.supportPhoneNumber.extension.trigger.click();
    await PAGE_INFORMATION.supportPhoneNumber.extension.firstCountryCode.click();
    await PAGE_INFORMATION.supportPhoneNumber.number.fillIn('');
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.error.text, t('fs.common.phone_number_validation_error.phone_required'), "Error is rendered once we remove number");
    await PAGE_INFORMATION.supportPhoneNumber.number.fillIn('9090909090');
    assert.equal(PAGE_INFORMATION.supportPhoneNumber.error.text, t('fs.common.phone_number_validation_error.not_valid'), "Error is rendered once we entered invalid phone number");
	});
});
