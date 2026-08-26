import { module, test } from 'qunit';
import {
	getPlanBasedOrder,
	SERVICEBOT_APP_CONSTANTS
} from 'freshservice/constants/admin/servicebot/app_constants';
import {
	TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
	TEAMS_FEATURES_RENDER_ORDER,
	APP_SCREENSHOTS as MS_TEAMS_SCREENSHOTS,
	MS_TEAM_CONFIG,
	ACCOUNT_FEATURES as TEAMS_ACCOUNT_FEATURES
} from 'freshservice/constants/admin/servicebot/msteams';
import {
	SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
	SLACK_FEATURES_RENDER_ORDER,
	SLACK_APP_SCREENSHOTS,
	ACCOUNT_FEATURES as SLACK_ACCOUNT_FEATURES,
	SLACK_TEAM_CONFIG
} from 'freshservice/constants/admin/servicebot/slack';
import {
	GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING,
	GCHAT_FEATURES_RENDER_ORDER,
	GCHAT_CONFIG
} from 'freshservice/constants/admin/servicebot/gchat';

module('Unit | constants | admin/servicebot/app_constants', function () {
	const intlStub = { t: (key) => key };
	const ENTERPRISE_PLAN = 'Enterprise';
	const ENTERPRISE_ACCOUNT = {
		hasTempFeature: () => false
	};
	const ENTERPRISE_ACCOUNT_FOR_CONSTANTS = {
		subscription: { subscription_plan: ENTERPRISE_PLAN },
		hasTempFeature: () => false
	};
	const MSTEAMS_APP_CONFIG = {
		appFeaturesRenderOrder: { msteams: TEAMS_FEATURES_RENDER_ORDER },
		appScreenshots: { msteams: MS_TEAMS_SCREENSHOTS }
	};
	const SLACK_APP_CONFIG = {
		appFeaturesRenderOrder: { slack: SLACK_FEATURES_RENDER_ORDER },
		appScreenshots: { slack: SLACK_APP_SCREENSHOTS }
	};

	function featuresInitialStateMapIncludesVirtualAgent(constants) {
		return Object.prototype.hasOwnProperty.call(constants.featuresInitialStateMap, 'virtual_agent');
	}

	test('getPlanBasedOrder includes virtual_agent for msteams on Enterprise', function (assert) {
		const order = ['virtual_agent', 'collaborate', 'surveys'];
		const result = getPlanBasedOrder(
			ENTERPRISE_PLAN,
			order,
			TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
			ENTERPRISE_ACCOUNT
		);
		assert.true(result.includes('virtual_agent'), 'virtual_agent is in plan order for msteams on Enterprise');
		assert.true(result.includes('collaborate'), 'other features remain');
	});

	test('getPlanBasedOrder includes virtual_agent for slack on Enterprise', function (assert) {
		const order = ['virtual_agent', 'collaborate'];
		const result = getPlanBasedOrder(
			ENTERPRISE_PLAN,
			order,
			SLACK_PLAN_CUMULATIVE_FEATURE_MAPPING,
			ENTERPRISE_ACCOUNT
		);
		assert.true(result.includes('virtual_agent'), 'virtual_agent is in plan order for slack on Enterprise');
	});

	test('getPlanBasedOrder includes virtual_agent for gchat on Enterprise', function (assert) {
		const result = getPlanBasedOrder(
			ENTERPRISE_PLAN,
			GCHAT_FEATURES_RENDER_ORDER,
			GCHAT_PLAN_CUMULATIVE_FEATURE_MAPPING,
			ENTERPRISE_ACCOUNT
		);
		assert.true(
			result.includes('virtual_agent'),
			'virtual_agent is in plan order for gchat on Enterprise'
		);
	});

	test('getPlanBasedOrder is unchanged by chatAiAgentStudioEnabled', function (assert) {
		const order = ['virtual_agent', 'collaborate'];
		const withStudioFlag = getPlanBasedOrder(
			ENTERPRISE_PLAN,
			order,
			TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
			{ ...ENTERPRISE_ACCOUNT, chatAiAgentStudioEnabled: true }
		);
		const withoutStudioFlag = getPlanBasedOrder(
			ENTERPRISE_PLAN,
			order,
			TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
			{ ...ENTERPRISE_ACCOUNT, chatAiAgentStudioEnabled: false }
		);

		assert.deepEqual(
			withStudioFlag,
			withoutStudioFlag,
			'servicebot plan order does not depend on chatAiAgentStudioEnabled'
		);
		assert.true(withStudioFlag.includes('virtual_agent'));
	});

	test('SERVICEBOT_APP_CONSTANTS msteams includes virtual_agent in initial state map on Enterprise', function (assert) {
		const constants = SERVICEBOT_APP_CONSTANTS.msteams(
			intlStub,
			ENTERPRISE_PLAN,
			false,
			ENTERPRISE_ACCOUNT_FOR_CONSTANTS,
			MSTEAMS_APP_CONFIG
		);
		assert.true(
			featuresInitialStateMapIncludesVirtualAgent(constants),
			'featuresInitialStateMap includes virtual_agent for msteams on Enterprise'
		);
	});

	test('SERVICEBOT_APP_CONSTANTS slack includes virtual_agent in initial state map on Enterprise', function (assert) {
		const constants = SERVICEBOT_APP_CONSTANTS.slack(
			intlStub,
			ENTERPRISE_PLAN,
			false,
			ENTERPRISE_ACCOUNT_FOR_CONSTANTS,
			SLACK_APP_CONFIG
		);
		assert.true(
			featuresInitialStateMapIncludesVirtualAgent(constants),
			'featuresInitialStateMap includes virtual_agent for slack on Enterprise'
		);
	});
});

module('Unit | constants | admin/servicebot/gchat', function () {
	test('virtual_agent updateDisabled is true when ai_agent_deployed is true', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const virtualAgentConfig = GCHAT_CONFIG(intl, currentAccount).virtual_agent;

		virtualAgentConfig.updateDisabled({
			ai_agent_deployed: true,
			virtual_agent_with_esm: true
		});

		assert.true(virtualAgentConfig.disabled, 'toggle is disabled when an AI Studio agent is deployed on gchat');
		assert.true(
			virtualAgentConfig.showAiAgentStudioDeployedMessage,
			'inline message flag is set when an AI Studio agent is deployed on gchat'
		);
	});

	test('virtual_agent updateDisabled is false when ai_agent_deployed is false and ESM VA is available', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const virtualAgentConfig = GCHAT_CONFIG(intl, currentAccount).virtual_agent;

		virtualAgentConfig.updateDisabled({
			ai_agent_deployed: false,
			virtual_agent_with_esm: true
		});

		assert.false(virtualAgentConfig.disabled);
		assert.false(virtualAgentConfig.showAiAgentStudioDeployedMessage);
	});
});

module('Unit | constants | admin/servicebot/slack', function () {
	test('virtual_agent updateDisabled is true when ai_agent_deployed is true', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const virtualAgentConfig = SLACK_TEAM_CONFIG(intl, currentAccount).virtual_agent;

		virtualAgentConfig.updateDisabled({
			ai_agent_deployed: true,
			virtual_agent_with_esm: true
		});

		assert.true(virtualAgentConfig.disabled, 'toggle is disabled when an AI Studio agent is deployed on slack');
		assert.true(
			virtualAgentConfig.showAiAgentStudioDeployedMessage,
			'inline message flag is set when an AI Studio agent is deployed on slack'
		);
	});

	test('virtual_agent updateDisabled is false when ai_agent_deployed is false and ESM VA is available', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const virtualAgentConfig = SLACK_TEAM_CONFIG(intl, currentAccount).virtual_agent;

		virtualAgentConfig.updateDisabled({
			ai_agent_deployed: false,
			virtual_agent_with_esm: true
		});

		assert.false(virtualAgentConfig.disabled);
		assert.false(virtualAgentConfig.showAiAgentStudioDeployedMessage);
	});

	test('SLACK_ACCOUNT_FEATURES includes virtual_agent for Enterprise', function (assert) {
		const account = {
			virtualAgentEnabled: true,
			hasTempFeature: () => false
		};

		assert.true(
			SLACK_ACCOUNT_FEATURES('Enterprise', account).includes('virtual_agent'),
			'virtual_agent is in slack ACCOUNT_FEATURES on Enterprise'
		);
		assert.true(
			SLACK_ACCOUNT_FEATURES('Enterprise', {
				...account,
				chatAiAgentStudioEnabled: true
			}).includes('virtual_agent'),
			'chatAiAgentStudioEnabled does not remove virtual_agent from slack ACCOUNT_FEATURES'
		);
		assert.true(
			SLACK_ACCOUNT_FEATURES('Enterprise', account).includes('ticket_notifications'),
			'baseline starter feature ticket_notifications still present'
		);
		assert.true(
			SLACK_ACCOUNT_FEATURES('Enterprise', account).includes('contextual_collaboration'),
			'baseline starter feature contextual_collaboration still present'
		);
	});
});

module('Unit | constants | admin/servicebot/msteams', function () {
	test('virtual_agent updateDisabled is true when ai_agent_deployed is true', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const virtualAgentConfig = MS_TEAM_CONFIG(intl, currentAccount).virtual_agent;

		virtualAgentConfig.updateDisabled({
			ai_agent_deployed: true,
			virtual_agent_with_esm: true
		});

		assert.true(virtualAgentConfig.disabled, 'toggle is disabled when an AI Studio agent is deployed on msteams');
		assert.true(
			virtualAgentConfig.showAiAgentStudioDeployedMessage,
			'inline message flag is set when an AI Studio agent is deployed on msteams'
		);
	});

	test('virtual_agent updateDisabled is false when ai_agent_deployed is false and ESM VA is available', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const virtualAgentConfig = MS_TEAM_CONFIG(intl, currentAccount).virtual_agent;

		virtualAgentConfig.updateDisabled({
			ai_agent_deployed: false,
			virtual_agent_with_esm: true
		});

		assert.false(virtualAgentConfig.disabled);
		assert.false(virtualAgentConfig.showAiAgentStudioDeployedMessage);
	});

	test('virtual_agent updateState uses ml_suggestions and opt_for_advance_va when not legacy VA customer (non-MSP)', function (assert) {
		const intl = { t: (key) => key };
		const currentAccount = {
			hasFeature: () => false,
			hasTempFeature: () => false
		};
		const config = MS_TEAM_CONFIG(intl, currentAccount);
		const virtualAgentConfig = config.virtual_agent;

		virtualAgentConfig.updateState({
			configs: {
				legacy_va_customer: false,
				ml_suggestions: true,
				opt_for_advance_va: true
			},
			virtual_agent_with_esm: true
		});

		assert.true(
			virtualAgentConfig.state,
			'state reflects ml_suggestions and opt_for_advance_va when not legacy VA customer'
		);
	});

	test('TEAMS_ACCOUNT_FEATURES includes virtual_agent for Enterprise', function (assert) {
		const account = {
			virtualAgentEnabled: true,
			hasTempFeature: () => false
		};

		assert.true(
			TEAMS_ACCOUNT_FEATURES('Enterprise', account).includes('virtual_agent'),
			'virtual_agent is in msteams ACCOUNT_FEATURES on Enterprise'
		);
		assert.true(
			TEAMS_ACCOUNT_FEATURES('Enterprise', {
				...account,
				chatAiAgentStudioEnabled: true
			}).includes('virtual_agent'),
			'chatAiAgentStudioEnabled does not remove virtual_agent from msteams ACCOUNT_FEATURES'
		);
		assert.true(
			TEAMS_ACCOUNT_FEATURES('Enterprise', account).includes('ticket_notifications'),
			'baseline starter feature ticket_notifications still present'
		);
		assert.true(
			TEAMS_ACCOUNT_FEATURES('Enterprise', account).includes('contextual_collaboration'),
			'baseline starter feature contextual_collaboration still present'
		);
	});
});
