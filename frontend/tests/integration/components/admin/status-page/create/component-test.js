import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { set } from '@ember/object';
import { t } from 'ember-intl/test-support';
import { setupMirage } from "ember-cli-mirage/test-support";
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { getDomainName } from 'freshservice/utils/status-page/create';
import CREATE_STATUS_PAGE from 'freshservice/tests/pages/components/admin/status-page/create';

const TEST_USER = { timeZone: 'Mumbai' };

const STUB_ACCOUNT = {
	accountName: 'acemic',
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	full_domain: 'acemic-domain.status.freshservice.com'
}

module('Integration | Component | admin/status-page/create', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	async function renderComponent() {
		return render(hbs`<Admin::StatusPage::Create @model={{this.model}}/>`);
	}

	hooks.beforeEach(async function() {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(STUB_ACCOUNT);

		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		set(this, 'sinon', getSinonContext());
		this.router = this.owner.lookup('service:router'),

		//create a record
		this.model = this.store.createRecord('status-page', {
			name: STUB_ACCOUNT.accountName,
      domain: getDomainName(STUB_ACCOUNT.full_domain),
			private: false
		});
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
    this.owner.destroy("service:current-account");
		this.owner.destroy('service:store');
		this.owner.destroy('service:router');
	});

	test('Should render create form with default values', async function(assert) {
		await renderComponent();
		// assert if default values are rendered
		assert.equal(CREATE_STATUS_PAGE.statuspageName, STUB_ACCOUNT.accountName, "Statuspage name default value is rendered successfully");
		assert.equal(CREATE_STATUS_PAGE.statuspageUrl, getDomainName(STUB_ACCOUNT.full_domain), "Statuspage URL default value is rendered successfully");
	});

	test('should render error when input fields are empty', async function(assert) {
		await renderComponent();
		await CREATE_STATUS_PAGE.fillStatuspageName('');
		await CREATE_STATUS_PAGE.fillStatuspageUrl('');
		await CREATE_STATUS_PAGE.createStatusPage();
		assert.ok(CREATE_STATUS_PAGE.statuspageNameLabel.includes("This field can't be blank"), "empty name validation successful");
		assert.ok(CREATE_STATUS_PAGE.statuspageUrlLabel.includes("This field can't be blank"), "empty url validation successful");
		assert.ok(CREATE_STATUS_PAGE.statusPageType.isVisible, "status page type is rendered");
	});

	test('should render error when domain field is invalid', async function(assert) {
		await renderComponent();
		await CREATE_STATUS_PAGE.fillStatuspageUrl('-localhost');
		await CREATE_STATUS_PAGE.createStatusPage();
		assert.ok(CREATE_STATUS_PAGE.statuspageUrlLabel.includes(this.intl.t('fs.validation.invalid_domain_format')), "domain validation successful");
	});

	test('should create status page', async function(assert) {
		this.sinon.stub(this.router, 'transitionTo');
		await renderComponent();
		await CREATE_STATUS_PAGE.createStatusPage();
		// Assert
		assert.ok(this.router.transitionTo.calledWithMatch('admin.status-pages.show.manage.services'));
	});

	test('when the domain is already taken', async function(assert) {
		let dangerFlashSpy = spyFlashMessage('danger');
		this.server.domainAlreadyTakenError = true;
		await renderComponent();
		await CREATE_STATUS_PAGE.createStatusPage();
		// Assert
		assert.ok(await dangerFlashSpy.calledWithExactly(this.intl.t('fs.status_page.errors.domain.taken')));
	});

	test('should throw internal server error', async function(assert) {
		let dangerFlashSpy = spyFlashMessage('danger');
		this.server.internalServerError = true;
		await renderComponent();
		await CREATE_STATUS_PAGE.createStatusPage();
		// Assert
		assert.ok(await dangerFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')));
	});

	test('should render the preview', async function(assert) {
		await renderComponent();
		// Assert
		assert.equal(CREATE_STATUS_PAGE.tabTitleName, STUB_ACCOUNT.accountName, "tab title is rendered successfully");
		assert.ok(CREATE_STATUS_PAGE.allServices.includes(this.intl.t('fs.status_page.preview.all_services_label', {
			locale: 'en'
		})), "all services is rendered successfully");
	});

	test('should render status page type when sso flag is enabled', async function(assert) {
		// stubAccountAndCreateModel();
		await renderComponent();
		const statusPageTypeOptions = CREATE_STATUS_PAGE.statusPageType.options;

		assert.ok(CREATE_STATUS_PAGE.statusPageType.label.text.includes(t('fs.status_page.create.status_page_type.label')),"status page type field is rendered");
		assert.equal(statusPageTypeOptions[0].label.text, t('fs.status_page.create.status_page_type.public'), 'public type label is rendered');
		assert.equal(statusPageTypeOptions[0].description.text, t('fs.status_page.create.status_page_type.public_description'), 'public type description is rendered');
		assert.equal(statusPageTypeOptions[1].label.text, t('fs.status_page.create.status_page_type.private'), 'private type label is rendered');
		assert.equal(statusPageTypeOptions[1].description.text, t('fs.status_page.create.status_page_type.private_description'), 'private type description is rendered');
	});

	test('should rollback model changes on cancel click for new record', async function(assert) {
		assert.expect(2);
		await renderComponent();
		await CREATE_STATUS_PAGE.fillStatuspageName('changed-name');
		assert.true(this.model.hasDirtyAttributes, 'model has dirty attributes before cancel');
		await click('.status-pg-create-form-footer .btn-secondary');
		assert.true(this.model.isDeleted, 'new model record is deleted on cancel');
	});

	test('should be able to select status page type', async function(assert) {
		// stubAccountAndCreateModel();
		await renderComponent();
		const statusPageTypeOptions = CREATE_STATUS_PAGE.statusPageType.options;

		assert.ok(statusPageTypeOptions[0].radioInput.checked, 'Public is selected by default');
		//selecting private status page type
		await statusPageTypeOptions[1].radioInput.click();

		assert.ok(statusPageTypeOptions[1].radioInput.checked, 'Private option is selected');
	});
});
