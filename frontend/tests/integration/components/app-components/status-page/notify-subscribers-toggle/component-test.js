import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import EmberObject, { set } from '@ember/object';
import { t } from 'ember-intl/test-support';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import NotifyTogglePage from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

const notifyToggle = create(NotifyTogglePage);

const LABEL_KEY = 'fs.status_page.notify_subscribers_toggle.label';
const DESCRIPTION_KEY = 'fs.status_page.notify_subscribers_toggle.description';

module(
	'Integration | Component | app-components/status-page/notify-subscribers-toggle',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(function () {
			this.model = EmberObject.create({ notify_channels: null });
			this.labelKey = LABEL_KEY;
			this.descriptionKey = DESCRIPTION_KEY;
			this.disabled = false;
		});

		async function renderComponent() {
			await render(hbs`
				<AppComponents::StatusPage::NotifySubscribersToggle
					@model={{this.model}}
					@label={{t this.labelKey}}
					@description={{t this.descriptionKey}}
					@disabled={{this.disabled}}
				/>
			`);
		}

		test('[test-id: 61821049] renders label and description text', async function (assert) {
			await renderComponent();

			assert.ok(notifyToggle.isPresent, 'Notify toggle wrapper is rendered');
			assert.equal(notifyToggle.title.text, t(LABEL_KEY), 'Toggle label matches translation key');
			assert.equal(notifyToggle.description.text, t(DESCRIPTION_KEY), 'Toggle description matches translation key');
		});

		test('[test-id: 61821050, 61821051] sets notify_channels to [1] on insert when null', async function (assert) {
			await renderComponent();
			await settled();

			assert.deepEqual(this.model.notify_channels, [1], 'notify_channels defaults to [1] when initially null');
		});

		test('[test-id: 61821058] skips default when notify_channels already set', async function (assert) {
			set(this, 'model', EmberObject.create({ notify_channels: [] }));
			await renderComponent();
			await settled();

			assert.deepEqual(this.model.notify_channels, [], 'notify_channels is not overridden when already set');
		});

		test('[test-id: 61821049] renders disabled overlay when @disabled=true', async function (assert) {
			set(this, 'disabled', true);
			await renderComponent();

			assert.ok(notifyToggle.isPresent, 'Toggle wrapper is rendered when disabled');
			assert.ok(notifyToggle.disabledOverlay.isPresent, 'Disabled overlay is visible');
		});

		test('[test-id: 61821049] disabled overlay is absent when @disabled=false', async function (assert) {
			await renderComponent();

			assert.notOk(notifyToggle.disabledOverlay.isPresent, 'Disabled overlay is absent');
		});
	}
);
