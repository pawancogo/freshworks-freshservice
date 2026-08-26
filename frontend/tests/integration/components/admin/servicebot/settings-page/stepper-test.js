import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import StepperPage from 'freshservice/tests/pages/components/admin/servicebot/settings/stepper';
import Notifications from 'freshservice/tests/pages/components/admin/servicebot/slack/notifications';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | admin/servicebot/settings-page/stepper', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, { fs: { servicebot: { setup_notifications: 'Setup Notifications' } } });
	setupMirage(hooks);

	hooks.beforeEach(function () {
		let mockModel = {
			feature_configs: [{
					name: 'virtual_agent',
					configs: { virtual_agent: true },
			}],
			virtual_agent_with_esm: true,
		};
		stubCurrentAccount({
			hasVaSummarizeEnabled: true,
			isMultiturnSupportInSlackChannel: true
		});

		this.set('model', mockModel);
	});

	test('it should render the stepper modal with the correct class', async function (assert) {
		this.set('toggleStepperModal', () => {});

		await render(hbs`
			<Admin::Servicebot::SettingsPage::Stepper
				@toggleStepperModal={{this.toggleStepperModal}}
				@model={{this.model}}
				@isEnterprise={{true}}
			/>
		`);

		assert.ok(StepperPage.modal.isRendered, 'it should render stepper modal with expected class');
	});

	test('it should render the correct step headers', async function (assert) {
		this.set('toggleStepperModal', () => {});
		this.set('isEnterprise', true);

		await render(hbs`
			<Admin::Servicebot::SettingsPage::Stepper
				@toggleStepperModal={{this.toggleStepperModal}}
				@model={{this.model}}
				@isEnterprise={{this.isEnterprise}}
			/>
		`);

		assert.equal(StepperPage.steps.length, 2, 'There should be two steps rendered');
		assert.ok(StepperPage.steps.objectAt(0).isActive, 'The first step should be active');
	});

	test('it should show the correct content for the first step', async function (assert) {
		this.set('toggleStepperModal', () => {});
		this.set('isEnterprise', true);

		await render(hbs`
			<Admin::Servicebot::SettingsPage::Stepper
				@toggleStepperModal={{this.toggleStepperModal}}
				@model={{this.model}}
				@isEnterprise={{this.isEnterprise}}
			/>
		`);

		assert.equal(StepperPage.content.title, 'Setup Notifications', 'The content for the first step should render correctly');
	});

	test('it should not render the stepper-header when isEnterprise is false', async function (assert) {
		this.set('toggleStepperModal', () => {});
		this.set('isEnterprise', false);

		await render(hbs`
			<Admin::Servicebot::SettingsPage::Stepper
				@toggleStepperModal={{this.toggleStepperModal}}
				@model={{this.model}}
				@isEnterprise={{this.isEnterprise}}
			/>
		`);

		assert.notOk(StepperPage.header.isRendered, 'The stepper-header should not be rendered when isEnterprise is false');
	});

	test('it should move to the next step when nextStep action is called', async function (assert) {
		this.set('toggleStepperModal', () => {});
		this.set('isEnterprise', true);

		await render(hbs`
			<Admin::Servicebot::SettingsPage::Stepper
				@toggleStepperModal={{this.toggleStepperModal}}
				@model={{this.model}}
				@isEnterprise={{this.isEnterprise}}
			/>
		`);
		this.server.put('/api/_/slack', () => {
			return new Response(200, {}, {}); // Mock a 200 OK response
		});
		assert.equal(StepperPage.steps.objectAt(0).stepText, '1', 'The first step should be active initially');
		await Notifications.updateButton.click();

		assert.equal(StepperPage.steps.objectAt(1).stepText, '2', 'The second step should be active after clicking the next button');
	});
});
