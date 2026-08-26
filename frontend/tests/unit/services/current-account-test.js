import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { NON_TIME_TRACKING_PLANS } from 'freshservice/constants/common/time-entries';
import { POD_LIST_NAMES } from 'freshservice/constants/marketplace-util';
import { MOCK_ACCOUNT_DATA } from 'freshservice/tests/data/mock-current-account';
import window, { setupWindowMock } from 'ember-window-mock';

module('Unit | Service | current-account', function (hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(function () {
		this.storeService = this.owner.lookup('service:store');
		this.accountService = this.owner.lookup('service:current-account');
		window.ACCOUNT_ATTRIBUTES.bootstrap = MOCK_ACCOUNT_DATA;
	});

	test('service exists', function (assert) {
		assert.ok(this.accountService);
	});

	test('accountData returns correct bootstrap data', function (assert) {
		const PARTIAL_ACCOUNT_DATA = {
			id: 750000978,
			instance_id: 147,
			full_domain: "testaccountforbr11.freshblr.com",
			subscription: {
				state: "trial",
				subscription_plan: "Enterprise"
			}
		}
		window.ACCOUNT_ATTRIBUTES.bootstrap = PARTIAL_ACCOUNT_DATA;
		assert.deepEqual(this.accountService.accountData, PARTIAL_ACCOUNT_DATA);
	});

	test('accountDateFormat returns correct date format', function (assert) {
		const expectedFormat = helpdeskDateFormats[MOCK_ACCOUNT_DATA.date_format];
		assert.equal(this.accountService.accountDateFormat, expectedFormat);
	});

	test('tinyMceHostingMode returns "cloud" when tinymce_editor_hosting_mode is "cloud"', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.tinymce_editor_hosting_mode = 'cloud';
		assert.equal(this.accountService.tinyMceHostingMode, 'cloud');
	});

	test('tinyMceHostingMode defaults to "self-hosted" for missing/empty/invalid values', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.tinymce_editor_hosting_mode = undefined;
		assert.equal(this.accountService.tinyMceHostingMode, 'self-hosted');

		window.ACCOUNT_ATTRIBUTES.bootstrap.tinymce_editor_hosting_mode = '';
		assert.equal(this.accountService.tinyMceHostingMode, 'self-hosted');

		window.ACCOUNT_ATTRIBUTES.bootstrap.tinymce_editor_hosting_mode = 'self-hosted';
		assert.equal(this.accountService.tinyMceHostingMode, 'self-hosted');

		window.ACCOUNT_ATTRIBUTES.bootstrap.tinymce_editor_hosting_mode = 'invalid';
		assert.equal(this.accountService.tinyMceHostingMode, 'self-hosted');
	});

	test('isMultiWorkspaceMode returns correct value', function (assert) {
		assert.ok(this.accountService.isMultiWorkspaceMode);

		window.ACCOUNT_ATTRIBUTES.bootstrap.is_single_ws_mode = true;
		assert.notOk(this.accountService.isMultiWorkspaceMode);
	});

	test('hasTimeTrackingFeature returns correct value', function (assert) {
		let expectedValue = !NON_TIME_TRACKING_PLANS.includes(MOCK_ACCOUNT_DATA.subscription.subscription_plan);
		assert.equal(this.accountService.hasTimeTrackingFeature, expectedValue);

		window.ACCOUNT_ATTRIBUTES.bootstrap.subscription.subscription_plan = NON_TIME_TRACKING_PLANS[0];
		assert.false(this.accountService.hasTimeTrackingFeature);
	});

	test('getPodRegion returns correct region', function (assert) {
		const expectedRegion = POD_LIST_NAMES[MOCK_ACCOUNT_DATA.marketplace.pod.toLowerCase()];
		assert.equal(this.accountService.getPodRegion(), expectedRegion);
	});

	test('isSuspended returns correct value', function (assert) {
		assert.notOk(this.accountService.isSuspended());

		window.ACCOUNT_ATTRIBUTES.bootstrap.subscription.state = 'suspended';
		assert.true(this.accountService.isSuspended());
	});

	test('isActive returns correct value', function (assert) {
		assert.notOk(this.accountService.isActive());

		window.ACCOUNT_ATTRIBUTES.bootstrap.subscription.state = 'active';
		assert.true(this.accountService.isActive());
	});

	test('getTinyMceContentCss returns dew colors and numbers stylesheets', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.dew_styles_path = '/cdn/dew-styles';
		assert.deepEqual(this.accountService.getTinyMceContentCss(), [
			'/cdn/dew-styles/colors.css',
			'/cdn/dew-styles/numbers.css',
			'/cdn/dew-styles/fonts.css',
		]);
	});

	test('overrideAccountAttribute sets the attribute correctly', function (assert) {
		this.accountService.overrideAccountAttribute('language', 'fr');
		assert.equal(window.ACCOUNT_ATTRIBUTES.bootstrap.language, 'fr');
	});

	test('overrideAccountAttribute does nothing if ACCOUNT_ATTRIBUTES is not set in window object', function (assert) {
		window.ACCOUNT_ATTRIBUTES = undefined;
		this.accountService.overrideAccountAttribute('language', 'fr');
		assert.notOk(window.ACCOUNT_ATTRIBUTES);
		window.ACCOUNT_ATTRIBUTES = { bootstrap: MOCK_ACCOUNT_DATA };
	});

	test('hasFeature returns correct value', function (assert) {
		assert.ok(this.accountService.hasFeature('audit_log'));
		assert.notOk(this.accountService.hasFeature('non_existing_feature'));
	});

	test('hasAnyFeature returns correct value', function (assert) {
		assert.ok(this.accountService.hasAnyFeature('audit_log', 'non_existing_feature'));
		assert.notOk(this.accountService.hasAnyFeature('non_existing_feature_1', 'non_existing_feature_2'));
	});

	test('hasAllFeatures returns correct value', function (assert) {
		assert.ok(this.accountService.hasAllFeatures('audit_log', 'sandbox_display'));
		assert.notOk(this.accountService.hasAllFeatures('audit_log', 'non_existing_feature'));
	});

	test('hasTempFeature returns correct value', function (assert) {
		assert.notOk(this.accountService.hasTempFeature('non_existing_temp_feature'));
	});

	test('isD42Enabled returns correct value when temp feature is enabled', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.temp_features = {
			itam_powered_from_device42: true
		};
		assert.true(this.accountService.isD42Enabled);
	});

	test('isD42Enabled returns false when temp feature is not present', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.temp_features = {};
		assert.notOk(this.accountService.isD42Enabled);
	});

	test('isTranslationImprovedUXEnabled returns true when ai_copilot_translation_ux_improvements is enabled', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.temp_features = {
			ai_copilot_translation_ux_improvements: true
		};
		assert.true(this.accountService.isTranslationImprovedUXEnabled);
	});

	test('isTranslationImprovedUXEnabled returns false when ai_copilot_translation_ux_improvements is not present', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.temp_features = {};
		assert.notOk(this.accountService.isTranslationImprovedUXEnabled);
	});

	test('getCsrfToken returns correct token', function (assert) {
		const TEST_TOKEN = 'test_csrf_token';
		window.USER_ATTRIBUTES.meta.csrf_token = TEST_TOKEN;
		assert.equal(this.accountService.getCsrfToken(), TEST_TOKEN);
	});

	test('isCurrentWsIncidentEnabled returns correct value', function (assert) {
		assert.ok(this.accountService.isCurrentWsIncidentEnabled());

		window.ACCOUNT_ATTRIBUTES.bootstrap.incident_enabled_workspaces = [3];
		assert.notOk(this.accountService.isCurrentWsIncidentEnabled());
	});

	test('isCurrentWsMajorIncidentEnabled returns correct value', function (assert) {
		assert.ok(this.accountService.isCurrentWsMajorIncidentEnabled());

		window.ACCOUNT_ATTRIBUTES.bootstrap.current_workspace_id = 1;
		assert.notOk(this.accountService.isCurrentWsMajorIncidentEnabled());
	});

	test('isMajorIncidentEnabledWorkspace returns correct value', function (assert) {
		assert.ok(this.accountService.isMajorIncidentEnabledWorkspace(2));
		assert.notOk(this.accountService.isMajorIncidentEnabledWorkspace(1));
	});

	test('isAMSEnabledWorkspace returns correct value', function (assert) {
		let wsId = 2;
		assert.ok(this.accountService.isAMSEnabledWorkspace(wsId));

		wsId= 1;
		assert.notOk(this.accountService.isAMSEnabledWorkspace(wsId));
	});

	test('getWorkspaceNameById returns correct name', function (assert) {
		assert.equal(this.accountService.getWorkspaceNameById(1), 'Global');
		assert.equal(this.accountService.getWorkspaceNameById(2), 'IT');
		assert.equal(this.accountService.getWorkspaceNameById(3), 'HR');
	});

	test('hasWorkspaceFeature returns correct value', function (assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.workspace_features = ['feature1', 'feature2'];
		assert.ok(this.accountService.hasWorkspaceFeature('feature1'));
		assert.notOk(this.accountService.hasWorkspaceFeature('feature3'));
	});

	test('hasFreddyConfig returns expected value', function(assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.response_suggester_enabled = null;
		assert.notOk(this.accountService.hasFreddyConfig('response_suggester_enabled'));
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.response_suggester_enabled = true;
		assert.ok(this.accountService.hasFreddyConfig('response_suggester_enabled'));
	});

	test('workspaceOrderedIds returns workspace order ids', function(assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.workspaces_ids_ordered = [3,2,1];
		assert.deepEqual(this.accountService.workspaceOrderedIds, [3,2,1]);
	});

	module('Freddy Configuation', function() {

	test('isSAGeneratorEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isSAGeneratorEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.sa_generator_enabled = null;
		assert.notOk(this.accountService.isSAGeneratorEnabled);
	});
	test('isTicketSummaryEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isTicketSummaryEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.ticket_summary_enabled = null;
		assert.notOk(this.accountService.isTicketSummaryEnabled);
	});
	test('isTicketResolutionNotesEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isTicketResolutionNotesEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.ticket_resolution_notes_enabled = null;
		assert.notOk(this.accountService.isTicketResolutionNotesEnabled);
	});
	test('isWritingAssistantEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isWritingAssistantEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.writing_assistant_enabled = null;
		assert.notOk(this.accountService.isWritingAssistantEnabled);
	});
	test('freddyCopilotLicenseCount returns expected value', function(assert) {
		assert.ok(this.accountService.freddyCopilotLicenseCount);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_copilot_lic_count = null;
		assert.notOk(this.accountService.freddyCopilotLicenseCount);
	});
	test('freddyCopilotUsedLicenseCount returns expected value', function(assert) {
		assert.ok(this.accountService.freddyCopilotUsedLicenseCount);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_copilot_used_lic_count = null;
		assert.notOk(this.accountService.freddyCopilotUsedLicenseCount);
	});
	test('isResponseSuggesterEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isResponseSuggesterEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.response_suggester_enabled = null;
		assert.notOk(this.accountService.isResponseSuggesterEnabled);
	});
	test('isFreddyConfigsEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isFreddyConfigsEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_configs_enabled = null;
		assert.notOk(this.accountService.isFreddyConfigsEnabled);
	});
	test('hasFreddyInsightFeatureEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.hasFreddyInsightFeatureEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_insight_feature_enabled = null;
		assert.notOk(this.accountService.hasFreddyInsightFeatureEnabled);
	});
	test('hasFreddyInsightsConfigEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.hasFreddyInsightsConfigEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_insights_config_enabled = null;
		assert.notOk(this.accountService.hasFreddyInsightsConfigEnabled);
	});
	test('isTfsEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isTfsEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.is_tfs_enabled = null;
		assert.notOk(this.accountService.isTfsEnabled);
	});
	test('hasFreddyInsightsEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.hasFreddyInsightsEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_insights_enabled = null;
		assert.notOk(this.accountService.hasFreddyInsightsEnabled);
	});
	test('hasVaSummarizeEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.hasVaSummarizeEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.va_summarize_enabled = null;
		assert.notOk(this.accountService.hasVaSummarizeEnabled);
	});
	test('showFreddyAIRoles returns expected value', function(assert) {
		assert.ok(this.accountService.showFreddyAIRoles);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.show_freddy_ai_roles = null;
		assert.notOk(this.accountService.showFreddyAIRoles);
	});
	test('hasFreddyMigrationEnterpriseAddon returns expected value', function(assert) {
		assert.ok(this.accountService.hasFreddyMigrationEnterpriseAddon);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_migration_enterprise_addon = null;
		assert.notOk(this.accountService.hasFreddyMigrationEnterpriseAddon);
	});
	test('skipFreddyAddonCheck returns expected value', function(assert) {
		assert.ok(this.accountService.skipFreddyAddonCheck);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.skip_freddy_addon_check = null;
		assert.notOk(this.accountService.skipFreddyAddonCheck);
	});
	test('isSimilarIncidentSuggesterEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isSimilarIncidentSuggesterEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.similar_incident_suggester_enabled = null;
		assert.notOk(this.accountService.isSimilarIncidentSuggesterEnabled);
	});

	test('isSurveyAssistEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isSurveyAssistEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.survey_assist_enabled = null;
		assert.notOk(this.accountService.isSurveyAssistEnabled);
	});

	test('freddyAgentSkillState returns expected value', function(assert) {
		assert.equal(this.accountService.freddyAgentSkillState, 'COMPLETED');
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_agent_skill_state = 'IN_PROGRESS';
		assert.equal(this.accountService.freddyAgentSkillState, 'IN_PROGRESS');
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_agent_skill_state = 'NOT_ELIGIBLE';
		assert.equal(this.accountService.freddyAgentSkillState, 'NOT_ELIGIBLE');
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_agent_skill_state = null;
		assert.notOk(this.accountService.freddyAgentSkillState);
	});

	test('isFreddyAgentSkillEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isFreddyAgentSkillEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_agent_skill_enabled = false;
		assert.notOk(this.accountService.isFreddyAgentSkillEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_agent_skill_enabled = null;
		assert.notOk(this.accountService.isFreddyAgentSkillEnabled);
	});

	test('isFreddySkillsetEnabled returns expected value', function(assert) {
		assert.ok(this.accountService.isFreddySkillsetEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_skillset_enabled = false;
		assert.notOk(this.accountService.isFreddySkillsetEnabled);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.freddy_skillset_enabled = null;
		assert.notOk(this.accountService.isFreddySkillsetEnabled);
	});

	test('isAgentSkillDataConfigured returns expected value', function(assert) {
		assert.ok(this.accountService.isAgentSkillDataConfigured);
		window.ACCOUNT_ATTRIBUTES.bootstrap.freddy_configs.agent_skills_configured = null;
		assert.notOk(this.accountService.isAgentSkillDataConfigured);
	});

	test('hasMultiplePortals returns true when portalsCount is greater than 1', function(assert) {
		assert.expect(3);
		window.ACCOUNT_ATTRIBUTES.bootstrap.portals_count = 3;
		assert.ok(this.accountService.hasMultiplePortals);

		window.ACCOUNT_ATTRIBUTES.bootstrap.portals_count = 1;
		assert.notOk(this.accountService.hasMultiplePortals);

		window.ACCOUNT_ATTRIBUTES.bootstrap.portals_count = 0;
		assert.notOk(this.accountService.hasMultiplePortals);
	});

	test('msp returns expected value based on mode', function(assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.mode = 'msp';
		assert.ok(this.accountService.msp);
	});

	test('msp returns expected value based on false', function(assert) {
		window.ACCOUNT_ATTRIBUTES.bootstrap.mode = 'itsm';
		assert.notOk(this.accountService.msp);
	});

	test('MSP_ENV: hasTimeTrackingFeature returns correct value', function (assert) {
		let expectedValue = !NON_TIME_TRACKING_PLANS.includes(MOCK_ACCOUNT_DATA.subscription.subscription_plan);
		assert.equal(this.accountService.hasTimeTrackingFeature, expectedValue);

		// Statrter plan has time tracking feature in MSP mode
		window.ACCOUNT_ATTRIBUTES.bootstrap.subscription.subscription_plan = 'Starter'
		assert.true(this.accountService.hasTimeTrackingFeature);

		window.ACCOUNT_ATTRIBUTES.bootstrap.subscription.subscription_plan = NON_TIME_TRACKING_PLANS[0];
		assert.false(this.accountService.hasTimeTrackingFeature);
	});
});

});
