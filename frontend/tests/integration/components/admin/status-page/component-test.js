import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { getDomainName } from 'freshservice/utils/status-page/create';
import { STATUS_PAGE_CONFIG_CARDS } from 'freshservice/constants/admin/status-page/common';
import STATUS_PAGE from 'freshservice/tests/pages/components/admin/status-page/status-page';

const TEST_USER = { feature: ["status_page"], timeZone: 'Mumbai' };
const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	accountName: 'acemic',
	full_domain: 'acemic-domain.status.freshservice.com'
}
const unTranslatedKeys = {
  titleContent: 'fs.status_page.details_page.manage_status_page',
  successMsg: 'fs.applications.feedback_form.reply_note_two',
	securityCard: 'fs.status_page.details_page.security_settings'
}

async function renderStatusPage(self, opts) {
	if(opts) {
		self.server.createList("status-page", 1, opts);
	}
	else {
		self.server.createList("status-page", 1);
	}
	const model = await self.store.findAll('status-page');
	self.model = model.firstObject;

	//render component
	await render(hbs`<Admin::StatusPage @model={{this.model}}/>`);
}

module('Integration | Component | admin | status-page', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
  setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(STUB_ACCOUNT);

		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
    this.owner.destroy("service:current-account");
		this.owner.destroy('service:store');
	});

	test('Should render status page landing scenario with account name and domain', async function(assert) {
		await renderStatusPage(this, {
			"name": STUB_ACCOUNT.accountName,
      "domain": getDomainName(STUB_ACCOUNT.full_domain)
		});

		// assert if default values are rendered
		assert.equal(STATUS_PAGE.titleContent, t(unTranslatedKeys.titleContent), "Statuspage title is rendered successfully");
    assert.equal(STATUS_PAGE.domainText, `https://${STUB_ACCOUNT.full_domain}`, 'Statuspage public page URL is rendered successfully')
	});

  test('Should open feedback widget when we click on the button', async function(assert) {
		await renderStatusPage(this);

    await STATUS_PAGE.clickFeedbackBtn();

    assert.equal(STATUS_PAGE.hasDisabledSubmitBtn, 'disabled', 'Submit button is disabled there there is no content in message box');
  });

  test('Should send feedback message for status page and getting success message', async function(assert) {
		await renderStatusPage(this);

    await STATUS_PAGE.clickFeedbackBtn();

    await STATUS_PAGE.fillMessage('Feedback given');

    await STATUS_PAGE.clickSubmitBtn();

    assert.equal(STATUS_PAGE.titleContent, t(unTranslatedKeys.titleContent), "Statuspage title is rendered successfully");
  });

  test('Should send feedback message for status page and getting failure response', async function(assert) {

    let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = t("fs.errors.something_went_wrong");
		await renderStatusPage(this);

    await STATUS_PAGE.clickFeedbackBtn();

    await STATUS_PAGE.fillMessage(' ');

    await STATUS_PAGE.clickSubmitBtn();

    assert.ok(
      failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG),
      "Expected failure toastr is shown"
    );
  });

	test('[test-id: 61809346] Should display all the status page cards including Security settings', async function(assert) {

		await renderStatusPage(this);
		assert.expect(STATUS_PAGE.cardsList.length + 1);

		assert.equal(STATUS_PAGE.cardsList.length, 6, 'Status page cards are added successfully');

		STATUS_PAGE.cardsList.forEach((card, index) => {
			assert.equal(card.name, t(STATUS_PAGE_CONFIG_CARDS[index].title), 'Card title is rendered successfully');
		});

  });
});
