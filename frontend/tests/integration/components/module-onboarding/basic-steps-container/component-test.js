import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupWindowMock } from 'ember-window-mock';

const TEST_ACCOUNT = {
	subscription: {
		account_in_trail: true
	},
	accountData: {
		im_sandbox: false
	},
	isSandbox: false
};

const TEST_USER = {
	privileges: ['manage_agents']
};

module('Integration | Component | module-onboarding/basic-steps-container', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		stubRouter();
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	test('should show customize agent portal step when showAgentPortalCustomizationStep is true', async function (assert) {
		window.portalPrefsCache = {
			newDewSignUp: 'true'
		};

		this.set('workspaceId', 1);
		this.set('emailConfigTopic', 'onboarding-email-config-setup');
		this.set('data', {
			onboarding: {
				setup_email: false,
				setup_portal: false,
				invite_agents: false,
				customize_agent_portal: false
			}
		});
		this.set('toggleModal', () => {});

		await render(hbs`<ModuleOnboarding::BasicStepsContainer
			@workspaceId={{this.workspaceId}}
			@emailConfigTopic={{this.emailConfigTopic}}
			@data={{this.data}}
			@toggleModal={{this.toggleModal}}
		/>`);

		assert.dom('[data-test-id="customize-agent-portal"]').exists('Customize agent portal step should be visible');
	});

	test('customizeAgentPortalHref should return correct href', async function (assert) {
		window.portalPrefsCache = {
			newDewSignUp: 'true'
		};

		this.set('workspaceId', 1);
		this.set('emailConfigTopic', 'onboarding-email-config-setup');
		this.set('data', {
			onboarding: {
				setup_email: false,
				setup_portal: false,
				invite_agents: false,
				customize_agent_portal: false
			}
		});
		this.set('toggleModal', () => {});

		await render(hbs`<ModuleOnboarding::BasicStepsContainer
			@workspaceId={{this.workspaceId}}
			@emailConfigTopic={{this.emailConfigTopic}}
			@data={{this.data}}
			@toggleModal={{this.toggleModal}}
		/>`);

		assert.dom('[data-test-id="customize-agent-portal"]').hasAttribute('href', '/account/portal-preference', 'Customize agent portal link has correct href');
	});
});

