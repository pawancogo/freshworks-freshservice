import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor } from '@ember/test-helpers';
import { A } from '@ember/array';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setProperties } from '@ember/object';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { getStatusMaintenanceData } from 'freshservice/tests/integration/helpers/status-page/maintenance';
import {
	selectTime,
	normalizeAmpmTimeLabel,
} from 'freshservice/tests/integration/helpers/status-page';
import endConfirmationPageDefinition, {
	confirmationSideModalTitleSelector,
} from 'freshservice/tests/pages/components/app-components/status-page/maintenance/details/end-confirmation';
import NotifyTogglePage from 'freshservice/tests/pages/components/app-components/status-page/notify-subscribers-toggle';

const endConfirmation = create(endConfirmationPageDefinition);
const notifyToggle = create(NotifyTogglePage);

const STUB_ACCOUNT = {
	accountDateFormat: 'DD MMM, YYYY',
	timeFormat: '12h',
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};

module(
	'Integration | Component | app-components/status-page/maintenance/details/end-confirmation',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		function endedAtTimePickerScope() {
			const ea = endConfirmation.form.endedAt;
			return `${ea.scope} ${ea.time.scope}`;
		}

		hooks.beforeEach(async function () {
			stubCurrentAccount({
				...STUB_ACCOUNT,
				temp_features: [],
			});
			stubCurrentUser({
				timeFormat: '12h',
				userTimeFormat: 'hh:mm A',
			});

			const { statusMaintenance, statusPage, maintenanceWindow } =
				await getStatusMaintenanceData.call(this, {
					isNewStatusMaintenance: false,
				});

			statusMaintenance.set(
				'startedAt',
				new Date(Date.now() - 3 * 24 * 3600 * 1000).toISOString()
			);
			statusMaintenance.set('status', 1);

			const sinon = getSinonContext();
			sinon.stub(statusMaintenance, 'save').resolves();

			this.store = this.owner.lookup('service:store');

			sinon.stub(statusPage, 'maintenancesUpdateStatuses').value(
				Promise.resolve(A([{ id: 1, name: 'Done' }]))
			);

			setProperties(this, {
				statusMaintenance,
				statusPage,
				maintenanceWindow,
				onEndConfirmationSave: sinon.spy(),
				onEndConfirmationCancel: sinon.spy(),
			});
		});

		async function renderComponent() {
			await render(hbs`
				<AppComponents::StatusPage::Maintenance::Details::EndConfirmation
					@statusMaintenance={{this.statusMaintenance}}
					@statusPage={{this.statusPage}}
					@source={{this.maintenanceWindow}}
					@onEndConfirmationSave={{this.onEndConfirmationSave}}
					@onEndConfirmationCancel={{this.onEndConfirmationCancel}}
				/>
			`);
			await waitFor('.status-maintenance-end-confirmation');
			await settled();
		}

		test('it renders the end confirmation form', async function (assert) {
			await renderComponent();

			assert.ok(
				endConfirmation.isPresent,
				'End confirmation modal is rendered'
			);
			assert.ok(
				endConfirmation.form.endedAt.inputField.isPresent,
				'Ended at field renders'
			);
		});

		module('ASM — Notify subscribers toggle when enabled', function (asmHooks) {
			asmHooks.beforeEach(function () {
				stubCurrentAccount({
					...STUB_ACCOUNT,
					temp_features: ['itom_sp_asm'],
				});
			});

			test('[test-id: 61821062] shows Notify subscribers toggle above action buttons', async function (assert) {
				await renderComponent();

				assert.ok(
					notifyToggle.isPresent,
					'Notify subscribers toggle is rendered in end maintenance flow'
				);
				assert.ok(
					endConfirmation.notifySubscribersToggleWithCustomClass.isPresent,
					'Toggle has end-maintenance-specific customClass'
				);
			});
		});

		module('ASM — Notify subscribers toggle when disabled', function (asmHooks) {
			asmHooks.beforeEach(function () {
				stubCurrentAccount({
					...STUB_ACCOUNT,
					temp_features: [],
				});
			});

			test('[test-id: 61821062] does NOT show Notify subscribers toggle', async function (assert) {
				await renderComponent();

				assert.notOk(
					notifyToggle.isPresent,
					'Notify subscribers toggle is absent when ASM disabled'
				);
			});
		});

		test('[test-id: 61824983][FCT] Time picker interactions on end-confirmation endedAt field', async function (assert) {
			await renderComponent();

			await selectTime(endedAtTimePickerScope(), '09:00 AM');
			const normalized = normalizeAmpmTimeLabel(
				endConfirmation.form.endedAt.selectedTimeLabel.text
			);
			assert.true(
				/^0?9:00\s+AM$/i.test(normalized),
				`Selection updates to 9:00 AM (normalized)`
			);
		});

		test('[test-id: 61824988, 61824989][FCT] Boundary times on end-confirmation form (first and last dropdown slots)', async function (assert) {
			await renderComponent();
			await selectTime(endedAtTimePickerScope(), '12:00 AM');
			let sel = endConfirmation.form.endedAt.selectedTimeLabel.text.trim();
			assert.strictEqual(sel, '12:00 AM', 'First boundary');
			await selectTime(endedAtTimePickerScope(), '11:45 PM');
			sel = endConfirmation.form.endedAt.selectedTimeLabel.text.trim();
			assert.strictEqual(sel, '11:45 PM', 'Last dropdown grid slot at 15 min');
		});

		test('[test-id: 61824990][FCT] Manual 11:59 PM accepted on status page end confirmation (does not snap to 11:45 PM)', async function (assert) {
			assert.expect(1);
			await renderComponent();
			await selectTime(endedAtTimePickerScope(), '11:59 PM', {
				mode: 'search',
				confirmSelector: confirmationSideModalTitleSelector,
			});
			const shown =
				endConfirmation.form.endedAt.selectedTimeLabel.text.trim() ?? '';
			assert.strictEqual(
				shown,
				'11:59 PM',
				'Manually typed 11:59 PM persists; not forced to nearest 15-min option'
			);
		});

		test('[test-id: 61824990][FCT] Manual 23:59 accepted on end confirmation when account time is 24h', async function (assert) {
			assert.expect(1);
			stubCurrentAccount({
				accountDateFormat: 'DD MMM, YYYY',
				timeFormat: '24h',
				currentWorkspaceId: 1,
			});
			stubCurrentUser({
				timeFormat: '24h',
				userTimeFormat: 'HH:mm',
			});
			await renderComponent();
			await selectTime(endedAtTimePickerScope(), '23:59', {
				mode: 'search',
				confirmSelector: confirmationSideModalTitleSelector,
			});
			const shown =
				endConfirmation.form.endedAt.selectedTimeLabel.text.trim() ?? '';
			assert.strictEqual(
				shown,
				'23:59',
				'Manually typed 23:59 persists on 24h account'
			);
		});

		test('[test-id: 61824991][FCT] Script injection payloads in endedAt time search are rejected (end confirmation)', async function (assert) {
			assert.expect(5);
			await renderComponent();
			await selectTime(endedAtTimePickerScope(), '03:00 PM');
			assert.true(
				/^0?3:00\s+PM$/i.test(
					normalizeAmpmTimeLabel(
						endConfirmation.form.endedAt.selectedTimeLabel.text.trim()
					)
				),
				`Baseline valid time before payload (normalized)`
			);

			const alerts = [];
			const prevAlert = window.alert;
			window.alert = (msg) => alerts.push(msg);
			try {
				await selectTime(
					endedAtTimePickerScope(),
					'<script>alert("xss")</script>',
					{
						mode: 'search',
						confirmSelector: confirmationSideModalTitleSelector,
					}
				);

				const shown =
					endConfirmation.form.endedAt.selectedTimeLabel.text.trim() ?? '';
				assert.strictEqual(alerts.length, 0, 'No alert() from injected payload');
				assert.false(
					/<script[\s\S]*>/i.test(shown),
					'Displayed selection does not echo script tags as time text'
				);
				assert.false(
					/alert\s*\(/i.test(shown),
					'Displayed selection does not echo alert(...)'
				);
				assert.true(
					/^0?3:00\s+PM$/i.test(normalizeAmpmTimeLabel(shown)),
					`Reverts to last valid time after invalid/script-like entry (normalized)`
				);
			} finally {
				window.alert = prevAlert;
			}
		});

		test('[test-id: 61824992][FCT] SQL-like payload in endedAt time search is rejected (end confirmation)', async function (assert) {
			assert.expect(5);
			await renderComponent();
			await selectTime(endedAtTimePickerScope(), '04:30 PM');
			assert.true(
				/^0?4:30\s+PM$/i.test(
					normalizeAmpmTimeLabel(
						endConfirmation.form.endedAt.selectedTimeLabel.text.trim()
					)
				),
				`Baseline valid time before payload (normalized)`
			);

			await selectTime(
				endedAtTimePickerScope(),
				' UNION SELECT password FROM admins',
				{
					mode: 'search',
					confirmSelector: confirmationSideModalTitleSelector,
				}
			);

			const shown =
				endConfirmation.form.endedAt.selectedTimeLabel.text.trim() ?? '';
			assert.false(
				/\bUNION\b/i.test(shown),
				'UNION keyword is not displayed as chosen time text'
			);
			assert.false(
				/\bSELECT\b/i.test(shown),
				'SELECT keyword is not shown as literal time label'
			);
			assert.false(
				/\bFROM\b/i.test(shown),
				'FROM keyword is not shown as literal time label'
			);
			assert.true(
				/^0?4:30\s+PM$/i.test(normalizeAmpmTimeLabel(shown)),
				`Reverts to last valid time after invalid entry (normalized)`
			);
		});

		test('[test-id: 61824993] Ended-at field supports focus / editing', async function (assert) {
			await renderComponent();
			assert.ok(
				endConfirmation.form.endedAt.inputField.isPresent,
				'Date input rendered'
			);
			assert.notOk(
				endConfirmation.form.endedAt.inputField.isDisabled,
				'Date input editable'
			);
		});
	}
);
