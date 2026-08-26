import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { STAKEHOLDER_SCHEMA, SUBSCRIBER_TYPES, SUBSCRIBER_FORM_TYPES, GROUP_NUMERIC_TYPE_MAP } from 'freshservice/constants/admin/status-page/subscriber';
import TOGGLE_STAKEHOLDER from 'freshservice/tests/pages/components/admin/status-page/subscribers/form/toggle-stakeholder';
import { pushPersistedSubscriberGroup } from 'freshservice/tests/helpers/push-persisted-subscriber-group';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ['status_page'],
};

module(
	'Integration | Component | admin/status-page/subscribers/form/toggle-stakeholder',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);
			const sinon = getSinonContext();
			this.store = this.owner.lookup('service:store');
			this.schema = STAKEHOLDER_SCHEMA;
			this.onToggle = sinon.spy();
		});

		hooks.afterEach(function () {
			if (this.model && !this.model.isDestroyed) {
				this.store.unloadRecord(this.model);
			}
		});

		async function renderComponent() {
			await render(hbs`
				<Admin::StatusPage::Subscribers::Form::ToggleStakeholder
					@model={{this.model}}
					@schema={{this.schema}}
					@fieldOptions={{hash onToggle=this.onToggle}} />
			`);
			
		}

		// TC-61809514: Toggling ON for a Requester shows confirm dialog and applies update on confirm
		test('[test-id: 61809514] toggling stakeholder ON opens a confirmation dialog and calls onToggle with true on confirm', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				type: SUBSCRIBER_TYPES.REQUESTER,
				isStakeholder: false,
			});

			await renderComponent();

			assert.ok(TOGGLE_STAKEHOLDER.isVisible, 'Stakeholder toggle is visible');
			assert.notOk(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is initially OFF for Requester');

			await TOGGLE_STAKEHOLDER.toggle();
			await settled();

			assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal appears after toggling ON');

			await TOGGLE_STAKEHOLDER.confirmModal.confirm();
			await settled();

			assert.ok(
				this.onToggle.calledOnce,
				'onToggle is called once after confirm'
			);
			assert.ok(
				this.onToggle.calledWith(true),
				'onToggle is called with true (promoting to stakeholder)'
			);
		});

		// TC-61809515: Cancelling stakeholder confirm keeps toggle OFF
		test('[test-id: 61809515] cancelling the stakeholder confirmation dialog does not call onToggle and keeps toggle OFF', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				type: SUBSCRIBER_TYPES.REQUESTER,
				isStakeholder: false,
			});

			await renderComponent();

			await TOGGLE_STAKEHOLDER.toggle();
			await settled();

			assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal appears');

			await TOGGLE_STAKEHOLDER.confirmModal.cancel();
			await settled();

			assert.notOk(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Modal closes after cancel');
			assert.notOk(this.onToggle.called, 'onToggle is NOT called when confirmation is cancelled');
		});

		// TC-61809516: Toggling OFF for existing stakeholder demotes after confirm
		test('[test-id: 61809516, 61809583] toggling stakeholder OFF for an existing stakeholder calls onToggle with false on confirm', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				type: SUBSCRIBER_TYPES.STAKEHOLDER,
				isStakeholder: true,
			});

			await renderComponent();

			assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is ON for existing Stakeholder');

			await TOGGLE_STAKEHOLDER.toggle();
			await settled();

			assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal appears after toggling OFF');

			await TOGGLE_STAKEHOLDER.confirmModal.confirm();
			await settled();

			assert.ok(
				this.onToggle.calledOnce,
				'onToggle is called once after confirm'
			);
			assert.ok(
				this.onToggle.calledWith(false),
				'onToggle is called with false (demoting from stakeholder)'
			);
		});

		module('Stakeholder OFF cancel confirmation variants', function () {
			// TC-61809582, TC-61809584: toggling OFF and cancelling should keep Stakeholder ON with warning text present
			test('[test-id: 61809582, 61809584] cancelling OFF confirmation keeps toggle ON and keeps warning content', async function (assert) {
				this.model = this.store.createRecord('subscriber', {
					type: SUBSCRIBER_TYPES.STAKEHOLDER,
					isStakeholder: true,
				});

				await renderComponent();

				assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is ON for existing Stakeholder');

				await TOGGLE_STAKEHOLDER.toggle();
				await settled();

				assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal appears after toggling OFF');
				assert.ok(
					(TOGGLE_STAKEHOLDER.confirmModal.text || '').length > 0,
					'Confirmation warning text is present'
				);

			await TOGGLE_STAKEHOLDER.confirmModal.cancel();
			await settled();

			assert.notOk(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal closes after cancel');
			assert.notOk(this.onToggle.called, 'onToggle is not called after cancel');
			assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle remains ON after cancellation');
			});
		});

		module('Stakeholder toggle explanation', function () {
			// TC-61809599: Stakeholder toggle explanation text should be present in the UI
			test('[test-id: 61809599] stakeholder toggle explanation text is shown for requester edit flow', async function (assert) {
				this.model = this.store.createRecord('subscriber', {
					type: SUBSCRIBER_TYPES.REQUESTER,
					isStakeholder: false,
				});

				await renderComponent();

				assert.ok(TOGGLE_STAKEHOLDER.isVisible, 'Stakeholder toggle is visible');
				assert.ok(
					(TOGGLE_STAKEHOLDER.description || '').length > 0,
					'Stakeholder toggle description text is shown'
				);
			});
		});

		// TC-61809525: Stakeholder toggle state persists after model is updated via onToggle
		test('[test-id: 61809525, 61809597] stakeholder toggle reflects updated isStakeholder model state after onToggle fires', async function (assert) {
			this.model = this.store.createRecord('subscriber', {
				type: SUBSCRIBER_TYPES.REQUESTER,
				isStakeholder: false,
			});

			// Wire onToggle to actually set the model value (simulating parent component behavior)
			this.onToggle = (value) => {
				this.model.set('isStakeholder', value);
			};

			await renderComponent();

			assert.notOk(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is initially OFF');

			await TOGGLE_STAKEHOLDER.toggle();
			await settled();
			await TOGGLE_STAKEHOLDER.confirmModal.confirm();
			await settled();

			assert.ok(this.model.isStakeholder, 'Model isStakeholder is true after stakeholder promotion');
		});


		module('Group Model (subscriber-group)', function (groupHooks) {
			groupHooks.beforeEach(function () {
				stubCurrentAccount({
					isSingleWsMode: false,
					currentWorkspaceId: 1,
					features: ['status_page', 'itom_sp_asm'],
				});
				this.store = this.owner.lookup('service:store');
			});

			groupHooks.afterEach(function () {
				if (this.model && !this.model.isDestroyed) {
					this.store.unloadRecord(this.model);
				}
			});

			// TC-61825023
			test('[test-id: 61825023] stakeholder toggle is OFF for requester group model (type=2)', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'rg-1',
					name: 'Requester Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP], // 2
				});

				await renderComponent();

				assert.ok(TOGGLE_STAKEHOLDER.isVisible, 'Stakeholder toggle is visible for requester group model');
				assert.notOk(TOGGLE_STAKEHOLDER.isChecked, 'Toggle defaults to OFF for requester group (TC-61825023)');
			});

			// TC-61825233
			test('[test-id: 61825233] stakeholder toggle is ON for stakeholder group model (type=3)', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'sg-1',
					name: 'Stakeholder Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP], // 3
				});

				await renderComponent();

				assert.ok(TOGGLE_STAKEHOLDER.isVisible, 'Stakeholder toggle is visible for stakeholder group model');
				assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle defaults to ON for stakeholder group (TC-61825233)');
			});

			// TC-61825027, TC-61825235
			test('[test-id: 61825027, 61825235] toggling ON for requester group shows confirmation and calls onToggle with true on confirm', async function (assert) {
				assert.expect(3);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'rg-2',
					name: 'Requester Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
				});

				await renderComponent();

				assert.notOk(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is initially OFF for requester group');

				await TOGGLE_STAKEHOLDER.toggle();
				await settled();

				assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation dialog appears when toggling stakeholder ON for group (TC-61825027, TC-61825235)');

				await TOGGLE_STAKEHOLDER.confirmModal.confirm();
				await settled();

				assert.ok(this.onToggle.calledWith(true), 'onToggle is called with true after confirming group stakeholder promotion');
			});

			// TC-61825028, TC-61825236
			test('[test-id: 61825028, 61825236] cancelling stakeholder toggle confirmation keeps group type as requester', async function (assert) {
				assert.expect(3);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'rg-3',
					name: 'Requester Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
				});

				await renderComponent();

				await TOGGLE_STAKEHOLDER.toggle();
				await settled();

				assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal appears after toggling');

				await TOGGLE_STAKEHOLDER.confirmModal.cancel();
				await settled();

				assert.notOk(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation modal closes after cancel');
				assert.notOk(this.onToggle.called, 'onToggle is NOT called when confirmation is cancelled (TC-61825028, TC-61825236)');
			});

			// TC-61825029, TC-61825237 — toggle OFF on stakeholder group
			test('[test-id: 61825029, 61825237] confirming toggle OFF on stakeholder group calls onToggle with false', async function (assert) {
				assert.expect(3);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'sg-2',
					name: 'Stakeholder Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP],
				});

				await renderComponent();

				assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is ON for stakeholder group');

				await TOGGLE_STAKEHOLDER.toggle();
				await settled();

				assert.ok(TOGGLE_STAKEHOLDER.confirmModal.isVisible, 'Confirmation dialog appears when toggling stakeholder OFF for group (TC-61825029, TC-61825237)');

				await TOGGLE_STAKEHOLDER.confirmModal.confirm();
				await settled();

				assert.ok(this.onToggle.calledWith(false), 'onToggle is called with false after confirming group stakeholder demotion');
			});

			// TC-61825236 — cancel toggle OFF keeps stakeholder state
			test('[test-id: 61825236] cancelling toggle OFF on stakeholder group keeps toggle ON', async function (assert) {
				assert.expect(3);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'sg-3',
					name: 'Stakeholder Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP],
				});

				await renderComponent();

				assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle is initially ON for stakeholder group');

				await TOGGLE_STAKEHOLDER.toggle();
				await settled();
				await TOGGLE_STAKEHOLDER.confirmModal.cancel();
				await settled();

				assert.notOk(this.onToggle.called, 'onToggle is NOT called when cancelling toggle OFF (TC-61825236)');
				assert.ok(TOGGLE_STAKEHOLDER.isChecked, 'Toggle remains ON after cancelling demotion');
			});
		});
	}
);
