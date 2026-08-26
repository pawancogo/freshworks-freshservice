import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupWindowMock } from 'ember-window-mock';
import commonUtils from 'freshservice/utils/common';
import * as routesUtils from 'freshservice/utils/routes';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import personalisationPage from 'freshservice/tests/pages/components/module-onboarding/personalisation';

const TEST_ACCOUNT_1 = {
	subscription: {
		account_in_trail: true
	},
	accountData: {
		im_sandbox: false
	},
	hasTempFeature() {
		return true;
	},
	hasChangesData: true,
	primaryWorkspaceTicketId: 1,
	full_domain: 'localhost.freshservice-dev.com',
	isMultiWorkspaceMode: false,
	msp: true
};
const TEST_ACCOUNT_2 = {
	subscription: {
		account_in_trail: false
	},
	accountData: {
		im_sandbox: false
	},
	hasTempFeature() {
		return true;
	},
	primaryWorkspaceTicketId: 1,
	hasChangesData: true,
	full_domain: 'localhost.freshservice-dev.com',
	msp: false
};
const TEST_USER = {
	isSignupUser: true
};

module('Integration | Component | module-onboarding/personalisation', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);
	

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
		stubRouter();
		stubCurrentUser(TEST_USER);
		window.portalPrefsCache = window.portalPrefsCache || {};
		window.portalPrefsCache.newDewSignUp = 'false';
		this.store = this.owner.lookup('service:store');
		await this.store.pushPayload({ 'workspaces': [{
				"id": 2,
				"name": "HR",
				"description": "Best for managing HR cases including employee onboarding and offboarding",
				"primary": true,
				"state": "active",
				"preferences": {
					"logo_id": 1
				},
				"api_name": "hr",
				"template_type": "hr",
				"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
				"agent_ids": [14],
				"restricted": false,
				"deletable_workspace": true,
				"publishable_workspace": true
			}] 
		});
		const mockResponseLoadSampleDataSuccess = {
			onboarding: {
				setup_email: false,
				setup_portal: false,
				invite_agents: true
			},
			recommended_features: {
				ticketing: {
					create_ticket: false,
					resolve_ticket: false
				},
				helpdesk_management: {
					create_article: false,
					create_custom_fields: true
				},
				asset_management: {
					create_asset: false,
					create_software_asset: false,
					automate_asset_discovery: false
				},
				it_management: {
					create_schedule: false
				},
				change_management: {
					create_change: true,
					setup_cab: true,
					associate_change: true
				},
				esm: {
					create_workspace: false,
					setup_email_channel: false,
					raise_sr: false
				},
				journey: {
					create_journey: false,
					initiate_journey: false
				},
				doc_management: {
					create_doc_template: false
				}
			},
			more_recommendations: {
				popular_integrations: false,
				data_security: false
			}
		}
		this.server.get('/api/_/getting-started/account/meta', () => mockResponseLoadSampleDataSuccess);
		const response = { success: true }
		this.server.post('/api/_/getting-started/account/save-progress', () => response)
	});

	hooks.afterEach(function () {
		delete window.portalPrefsCache;
	});

	test('setup portal opening and closing functionality and create ticket click is working', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const router = this.owner.lookup('service:router');
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('[data-test-id="open-explore-portal"]').exists('portal opening button exists')
		await click('[data-test-id="open-explore-portal"]');

		assert.dom('[data-test-id="close-explore-portal"]').exists('portal closing button exists')
		await click('[data-test-id="close-explore-portal"]');

		await click('[data-test-id="create_ticket"]');
		assert.true(router.transitionTo.calledWithExactly('tickets.new') , 'tab route is working correctly for tickets');
	});

	test('create workspace click is working', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		this.sinon.stub(commonUtils, 'openUrl');
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('[data-test-id="create_workspace"]').exists('portal closing create workspace button exists')
		await click('[data-test-id="create_workspace"]');
		assert.ok(commonUtils.openUrl.calledOnce, "openUrl function was called once");
	});
	test('create article click is working', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const router = this.owner.lookup('service:router');
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('[data-test-id="create_article"]').exists('portal closing create_article button exists');
		await click('[data-test-id="create_article"]');
		assert.true(router.transitionTo.calledWithExactly('solutions.index.all_articles', 'all_articles') , 'tab route is working correctly for create article');
	});

	test('setup_email_channel click is working', async function (assert) {
		this.sinon.stub(commonUtils, 'openUrl');
		stubCurrentAccount(TEST_ACCOUNT_1);
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('[data-test-id="setup_email_channel"]').exists('portal closing setup_email_channel button exists')
		await click('[data-test-id="setup_email_channel"]');
		assert.ok(commonUtils.openUrl.calledOnce, "openUrl function was called once");

	});

	test('data_security click is working', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const windowStub = this.sinon.stub(window, 'open');
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('[data-test-id="data_security"]').exists('portal closing data_security button exists')
		await click('[data-test-id="data_security"]');
		assert.ok(windowStub.calledWithMatch('https://www.freshworks.com/security/', "_blank"), 'Opening new tab on click for data_security');
		windowStub.restore();
	});

	test('setup_cab click is working', async function (assert) {
		this.sinon.stub(commonUtils, 'openUrlInPjax');
		stubCurrentAccount(TEST_ACCOUNT_1);
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('[data-test-id="setup_cab"]').exists('portal closing setup_cab button exists')
		await click('[data-test-id="setup_cab"]');
		assert.ok(commonUtils.openUrlInPjax.calledOnce, "openUrlInPjax function was called once");
	});
	test('api call fail', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.get('/api/_/getting-started/account/meta', {}, 500);
		stubCurrentAccount(TEST_ACCOUNT_1);
		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.true(errorFlash.calledOnce , 'error occured');
	});
	test('create_schedule click is working', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const windowStub = this.sinon.stub(window, 'open');
		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.dom('[data-test-id="create_schedule"]').exists('create_schedule button exists')
		await click('[data-test-id="create_schedule"]');
		assert.ok(windowStub.calledWithMatch('/a/admin/itom/oncall-schedules', "_self"), 'Opening new tab on click for create_schedule');
		windowStub.restore();
	});
	test('automate_asset_discovery click is working', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const windowStub = this.sinon.stub(window, 'open');
		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.dom('[data-test-id="automate_asset_discovery"]').exists('automate_asset_discovery button exists')
		await click('[data-test-id="automate_asset_discovery"]');
		assert.ok(windowStub.calledWithMatch('/itil/scan_agents_ui', "_self"), 'Opening new tab on click for automate_asset_discovery');
		windowStub.restore();
	});
	test('Page is redirected to dashboard page if stub current account does not fulfill all required conditions', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_2);
		const router = this.owner.lookup('service:router');
		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.true(router.transitionTo.calledWithExactly('dashboard') , 'tab route is working correctly for dashboard');
	});

	test('should not show invite agents if user does not have manage_agent', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.notOk(find('.trigger-invite-users'), 'Invite users not rendered');
	});

	test('should show invite agents if user have manage_agent', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		stubCurrentUser({
			isSignupUser: true,
			privileges: ['manage_agents']
		});
		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.ok(find('.trigger-invite-users'), 'Invite users rendered');
	});
	test('workspaceIdBasedOnAccountMode shoould returns globalWorkspaceId when msp is true', async function(assert) {
		this.set('emailConfigTopic', 'onboarding-email-config-setup');
		stubCurrentAccount(TEST_ACCOUNT_1);

		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.dom('[data-test-id="setup-email"]').hasAttribute('href', '/ws/1/admin/email_configs?topic=onboarding-email-config-setup', 'The href should contain 1 when msp is true');
	  });

	  test('workspaceIdBasedOnAccountMode should returns primaryWorkspaceId when msp is false', async function(assert) {
		this.set('emailConfigTopic', 'onboarding-email-config-setup');
		stubCurrentAccount(TEST_ACCOUNT_2);

		await render(hbs`<ModuleOnboarding::Personalisation />`);
		assert.dom('[data-test-id="setup-email"]').hasAttribute('href', '/ws/2/admin/email_configs?topic=onboarding-email-config-setup', 'The href should contain 2 when msp is false');
	  });

	  test('MSP_ENV: should not show more personalisation section', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.notOk(find('.more-personalisation'), 'More personalisation section should not be visible for MSP accounts');
	  });

	test('MSP_ENV: should save progress on click of review support email pill', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);

		const personalizedOnboardingService = this.owner.lookup('service:personalizedOnboarding');
		const saveOnboardingProgressSpy = this.sinon.spy(personalizedOnboardingService, 'saveOnboardingProgress');

		await render(hbs`<ModuleOnboarding::Personalisation />`);

		await personalisationPage.reviewSupportEmailPill.click();

		assert.ok(
			saveOnboardingProgressSpy.calledWithMatch({ onboarding: { setup_email: true } }),
			'onboarding progress saved with setup_email step marked as complete'
		);
	});

	test('MSP_ENV: should save progress on click of review support portal pill', async function(assert) {
	stubCurrentAccount(TEST_ACCOUNT_1);

	const personalizedOnboardingService = this.owner.lookup('service:personalizedOnboarding');
	const saveOnboardingProgressSpy = this.sinon.spy(personalizedOnboardingService, 'saveOnboardingProgress');

	await render(hbs`<ModuleOnboarding::Personalisation />`);

	await personalisationPage.reviewSupportPortalPill.click();

	assert.ok(
		saveOnboardingProgressSpy.calledWithMatch({ onboarding: { setup_portal: true } }),
		'onboarding progress saved with setup_portal step marked as complete'
	);
});
	test('MSP_ENV: should show error message when saveOnboardingProgress fails', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const errorFlash = spyFlashMessage('danger');

		const personalizedOnboardingService = this.owner.lookup('service:personalizedOnboarding');
		this.sinon.stub(personalizedOnboardingService, 'saveOnboardingProgress').rejects(new Error('API Error'));

		await render(hbs`<ModuleOnboarding::Personalisation />`);

		await personalisationPage.reviewSupportEmailPill.click();

		assert.ok(
			errorFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
			'Error flash message should be shown when saveOnboardingProgress fails'
		);
	});

	test('create_journey click calls navigateToReactRoute for react page_type', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT_1);
		const navigateStub = this.sinon.stub(routesUtils, 'navigateToReactRoute');

		await render(hbs`<ModuleOnboarding::Personalisation />`);

		await click('.accordion-title-wrap.journey');
		await click('[data-test-id="create_journey"]');

		assert.ok(
			navigateStub.calledOnceWithExactly('admin/journey-configs'),
			'navigateToReactRoute is called with the React journey config path'
		);
	});

	test('MSP_ENV: visitFeature uses globalWorkspaceId for create_custom_fields with ws_hardrefresh', async function(assert) {		
		stubCurrentAccount(TEST_ACCOUNT_1);	
		let windowOpenStub = this.sinon.stub(window, 'open');

		this.set('personalisation_urls', {
			create_custom_fields: {
				page_type: 'ws_hardrefresh',
				url: '/admin/ticket_fields'
			}
		});
		this.set('globalWorkspaceId', 1);

		await render(hbs`<ModuleOnboarding::Personalisation 
			@personalisation_urls={{this.personalisation_urls}}
			@globalWorkspaceId={{this.globalWorkspaceId}} />`);

		await click('.accordion-title-wrap.helpdesk_management');
		await click('[data-test-id="create_custom_fields"]');
		assert.ok(
			windowOpenStub.calledWith('/ws/1/admin/form_fields/ticket#ticket_fields', '_self'),
			'window.open called with correct globalWorkspaceId URL for MSP step'
		);
	});

	test('Journey & Document actions should be rephased if primary WS is HR', async function (assert) {
		let accountData = TEST_ACCOUNT_1;
		accountData.msp = false;
		stubCurrentAccount(accountData);	
		await render(hbs`<ModuleOnboarding::Personalisation />`);

		assert.dom('.accordion-title-wrap.doc_management').exists('Doc management accordion exists');
		assert.dom('.accordion-title-wrap.doc_management').hasText(
			't:onboarding_personalisation.doc_management_hr:()',
			'Doc management accordion has the correct text for HR primary workspace'
		);

		assert.dom('.accordion-title-wrap.journey').exists('Journey accordion exists');
		assert.dom('.accordion-title-wrap.journey').hasText(
			't:onboarding_personalisation.journey_hr:()',
			'Journey accordion has the correct text for HR primary workspace'
		);
	});
});
