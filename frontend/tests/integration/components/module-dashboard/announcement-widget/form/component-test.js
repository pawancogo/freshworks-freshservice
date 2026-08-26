import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import MultiStepFormPageObject from 'freshservice/tests/pages/components/module-announcement/multi-step-form';
import BasicsPageObject from 'freshservice/tests/pages/components/module-announcement/basics';
import SchedulePageObject from 'freshservice/tests/pages/components/module-announcement/schedule';
import AudiencePageObject from 'freshservice/tests/pages/components/module-announcement/audience';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import SchedulePage from 'freshservice/tests/pages/components/module-announcement/multi-step-form/schedule';
import ChannelPage from 'freshservice/tests/pages/components/module-dashboard/announcement-widget/form/channel';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const MOCK_DATA = {
	announcementTitle: 'Scheduled Maintenance Downtime',
	announcementDescription: 'Our service will be undergoing scheduled maintenance on Sunday, May 15th at 10:00 PM EST. During this time, the service may be unavailable for up to 4 hours. We apologize for any inconvenience this may cause.',
	departmentSearchTerm: 'HR'
};

module('Integration | Component | module-dashboard/announcement-widget/form', function(hooks) {
	setupRenderingTest(hooks);
  setupFroalaEditor(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	async function setupProperties(context) {
		const store = context.owner.lookup('service:store');
		const announcement = store.createRecord('announcement');
		await store.findAll('workspace');
		context.setProperties({
			model: announcement,
			onCancel: () => {}
		});
	}

	async function goToAudienceTab() {
		await waitFor('[data-test-field-name="bodyHtml"] .fr-element', { timeout: 2000 });

		await BasicsPageObject.title(MOCK_DATA.announcementTitle);
		await BasicsPageObject.description(MOCK_DATA.announcementDescription);
		await BasicsPageObject.proceedToScheduleTab();
		await SchedulePageObject.proceedToAudienceTab();
	}

	hooks.beforeEach(function() {
		stubCurrentAccount({ temp_features: ["servicebot_announcements"] });
		stubCurrentUser({
			...PLAY_GOD_USER,
			userData: {
				privileged_workspaces: {
					create_announcements: [8]
				}
			}
		});
	});

	test('should serialize audience data when navigating away via tab click', async function(assert) {
		await setupProperties(this);

    await render(hbs`
			<ModuleDashboard::AnnouncementWidget::Form @model={{this.model}} @onCancel={{this.onCancel}} />
			<div id="announcement-actions"></div>
		`);
		await waitFor('[data-test-field-name="bodyHtml"] .fr-element', { timeout: 2000 });

		await BasicsPageObject.title(MOCK_DATA.announcementTitle);
		await BasicsPageObject.description(MOCK_DATA.announcementDescription);
		await BasicsPageObject.proceedToScheduleTab();

		await SchedulePageObject.proceedToAudienceTab();

		await AudiencePageObject.agentsAllRadio.click();

		await MultiStepFormPageObject.goToScheduleTab();

		assert.equal(this.model.visibility, 'agents_only');
	});

	test('should update visibility on form navigation', async function(assert) {
		await setupProperties(this);

    await render(hbs`
			<ModuleDashboard::AnnouncementWidget::Form
				@model={{this.model}}
				@onCancel={{this.onCancel}} />
			<div id="announcement-actions"></div>
		`);
		await waitFor('[data-test-field-name="bodyHtml"] .fr-element', { timeout: 2000 });

		await BasicsPageObject.title(MOCK_DATA.announcementTitle);
		await BasicsPageObject.description(MOCK_DATA.announcementDescription);
		await BasicsPageObject.proceedToScheduleTab();

		await SchedulePageObject.proceedToAudienceTab();

		await AudiencePageObject.agentsAllRadio.click();
		await AudiencePageObject.requestersAllRadio.click();
		await AudiencePageObject.proceedToChannelTab();

		await MultiStepFormPageObject.goBack();

		await AudiencePageObject.agentsNoneRadio.click();
		await FormFields.autocompleteSelectMultipleByText('departmentData', MOCK_DATA.departmentSearchTerm);
		await AudiencePageObject.proceedToChannelTab();

		assert.equal(this.model.visibility, 'grouped_visibility');
	});

	module('MSP Account - Announcement form', function(hooks) {
		hooks.beforeEach(async function () {
			await setupProperties(this);
			stubCurrentAccount({
				accountData: {
					mode: 'msp'
				},
				isMultiWorkspaceMode: true
			});
			const sinon = getSinonContext();
			this.formSuccessCallbackSpy = sinon.spy();
			await render(hbs`
				<ModuleDashboard::AnnouncementWidget::Form
					@model={{this.model}}
					@onCancel={{this.onCancel}}
					@formSuccessCallback={{this.formSuccessCallbackSpy}} />
				<div id="announcement-actions"></div>
			`);

		});

		test('MSP_ENV: should not render managedBy field in the basics form', async function(assert) {
			assert.ok(BasicsPageObject.manageBy.isHidden, 'it does not render managedBy field in msp account');
		});

		test('MSP_ENV: should go to next tab on clicking proceed button', async function(assert) {
			await waitFor('[data-test-field-name="bodyHtml"] .fr-element', { timeout: 2000 });

			await BasicsPageObject.title(MOCK_DATA.announcementTitle);
			await BasicsPageObject.description(MOCK_DATA.announcementDescription);
			await BasicsPageObject.proceedToScheduleTab();
			assert.ok(SchedulePage.startDate.isVisible, 'it renders Start Date');
			assert.ok(SchedulePage.endDate.isVisible, 'it renders End Date');
		});

		test('MSP_ENV: should render validation error if the basics form is invalid', async function(assert) {
			await waitFor('[data-test-field-name="bodyHtml"] .fr-element', { timeout: 2000 });
			await BasicsPageObject.description(MOCK_DATA.announcementDescription);
			await BasicsPageObject.proceedToScheduleTab();
			assert.equal(BasicsPageObject.titleFieldValidationError.text, "This field can't be blank", 'renders title validation error');
		});

		test('MSP_ENV: should be able correctly update visibility on selection of specific clients', async function(assert) {
			await goToAudienceTab();
			const contactOptions = AudiencePageObject.contacts.options;
			await contactOptions[2].input.click();
			await AudiencePageObject.specificClientsField.dropdown.input.click();
			await AudiencePageObject.specificClientsField.dropdown.input.fillIn('test');
			await AudiencePageObject.specificClientsField.dropdown.options[0].click();
			await AudiencePageObject.proceedToChannelTab();
			assert.equal(this.model.visibility, 'grouped_visibility', 'Visibility is set to grouped_visibility');
		});

		test('MSP_ENV: should render validation error for specific clients', async function(assert) {
			await goToAudienceTab();
			const contactOptions = AudiencePageObject.contacts.options;
			await contactOptions[2].input.click();
			await AudiencePageObject.proceedToChannelTab();
			assert.equal(AudiencePageObject.specificClientsField.validationError.text, "This field can't be blank", 'renders specific clients validation error');
		});

		test('MSP_ENV: should create announcement', async function(assert) {
			const sucessFlashSpy = spyFlashMessage('success');
			await goToAudienceTab();
			const contactOptions = AudiencePageObject.contacts.options;
			await contactOptions[2].input.click();
			await AudiencePageObject.specificClientsField.dropdown.input.click();
			await AudiencePageObject.specificClientsField.dropdown.input.fillIn('test');
			await AudiencePageObject.specificClientsField.dropdown.options[0].click();
			await AudiencePageObject.proceedToChannelTab();
			await ChannelPage.publishBtn.click();
			assert.ok(sucessFlashSpy.calledOnceWithExactly(t('fs.dashboard.announcements.created_message')), 'Announcement created successfully');
			assert.ok(this.formSuccessCallbackSpy.calledOnce, 'formSuccessCallback is called succesfully after creation of announcement');
		});
	});
});
