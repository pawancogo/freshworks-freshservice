import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, waitUntil } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Settings from 'freshservice/tests/pages/components/admin/post-incident-reports/settings/settings';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Response from 'ember-cli-mirage/response';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module(
	'Integration | Component | Admin | post-incident-reports/settings',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.intl = this.owner.lookup('service:intl');
			stubCurrentAccount(STUB_ACCOUNT);

			const sinon = getSinonContext();
			setProperties(this, {
				sinon,
				successFlash: spyFlashMessage('success'),
				dangerFlash: spyFlashMessage('danger'),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		const renderComponent = async () => {
			await render(hbs`<Admin::PostIncidentReports::Settings/>`);
		};

		test('it renders and displays toggle state', async function (assert) {
			
			await renderComponent();
			await waitFor(Settings.settings.toggle.scope);

			assert.strictEqual(
				Settings.settings.title.text,
				t('fs.post_incident_report.manage.settings.approvals.title'),
				'Settings title is rendered'
			);
			assert.strictEqual(
				Settings.settings.description.text,
				t('fs.post_incident_report.manage.settings.approvals.description'),
				'Settings description is rendered'
			);
			assert.ok(Settings.settings.toggle.isPresent, 'Toggle is rendered');
			assert.false(
				Settings.settings.toggle.isEnabled,
				'Toggle is disabled initially'
			);

			await Settings.settings.toggle.click();
			await waitFor(Settings.settings.toggle.scope);

			assert.ok(
				this.successFlash.calledOnce,
				'Toggle state updated successfully'
			);
			assert.true(
				Settings.settings.toggle.isEnabled,
				'Toggle is enabled after clicking'
			);
		});

		test('it shows failure message when loading PIR config fails', async function (assert) {
			this.server.get('/api/_/post-incident-reports/config', () => {
				return new Response(500);
			});

			await renderComponent();
			await waitUntil(() => this.dangerFlash.calledOnce, { timeout: 3000 });

			assert.ok(this.dangerFlash.calledOnce, 'Failed to load config');
			assert.ok(
				this.dangerFlash.calledWith(t('fs.errors.something_went_wrong')),
				'Correct API failure message is shown'
			);
		});

		test('it shows failure message and reverts toggle when saving PIR config fails', async function (assert) {

			this.server.put('/api/_/post-incident-reports/config', () => {
				return new Response(500);
			});

			await renderComponent();
			await waitFor(Settings.settings.toggle.scope);

			assert.false(
				Settings.settings.toggle.isEnabled,
				'Toggle is initially off'
			);

			await Settings.settings.toggle.click();
			await waitFor(Settings.settings.toggle.scope);

			assert.ok(
				this.dangerFlash.calledOnce,
				'Danger flash called on save failure'
			);
		});
	}
);
