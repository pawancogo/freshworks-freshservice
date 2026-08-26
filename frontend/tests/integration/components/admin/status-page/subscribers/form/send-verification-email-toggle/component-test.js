import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { SEND_VERIFICATION_EMAIL_SCHEMA, SUBSCRIBER_FORM_TYPES, GROUP_NUMERIC_TYPE_MAP } from 'freshservice/constants/admin/status-page/subscriber';
import SEND_VERIFICATION_EMAIL_TOGGLE from 'freshservice/tests/pages/components/admin/status-page/subscribers/send-verification-email-toggle';
import { pushPersistedSubscriberGroup } from 'freshservice/tests/helpers/push-persisted-subscriber-group';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ['status_page'],
};

module(
	'Integration | Component | admin/status-page/subscribers/form/send-verification-email-toggle',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);
			const sinon = getSinonContext();
			this.store = this.owner.lookup('service:store');
			this.model = this.store.createRecord('subscriber', { verificationRequired: true });
			this.schema = SEND_VERIFICATION_EMAIL_SCHEMA;
			this.onToggle = sinon.spy();
		});

		hooks.afterEach(function () {
			if (this.model && !this.model.isDestroyed) {
				this.store.unloadRecord(this.model);
			}
		});

		async function renderComponent() {
			await render(hbs`
				<Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
					@model={{this.model}}
					@dataTestId="send-verification-email-toggle"
					@schema={{this.schema}}
					@fieldOptions={{hash onToggle=this.onToggle}} />
			`);
			
		}

		// TC-61809488: Toggle is visible and default ON in Add mode
		// TC-61809555: Same for Add Stakeholder form
		test('[test-id: 61809488, 61809555, 61809620, 61809621, 61809655] send verification email toggle is displayed and checked by default', async function (assert) {
			assert.expect(4);
			await renderComponent();
			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isVisible, 'Send verification email toggle is visible');
			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Toggle is ON (checked) by default');
			assert.strictEqual(
				SEND_VERIFICATION_EMAIL_TOGGLE.description.trim(),
				this.intl.t('fs.status_page.subscribers.send_verification_email.description'),
				'Toggle label reads "Send a verification email to confirm subscription"'
			);
			assert.ok(
				SEND_VERIFICATION_EMAIL_TOGGLE.description.length > 0,
				'Description text is shown below the toggle'
			);
		});

		// Toggle is initially OFF when verificationRequired starts false
		test(' send verification email toggle is initially off when verificationRequired is false', async function (assert) {
			assert.expect(4);
			this.model.set('verificationRequired', false);
			await renderComponent();

			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isVisible, 'Send verification email toggle is visible');
			assert.notOk(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Toggle is OFF (unchecked) when initial state is false');

			await SEND_VERIFICATION_EMAIL_TOGGLE.toggle();
			await settled();
			assert.notOk(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal is not shown when toggling ON');
			assert.ok(this.onToggle.calledWith(true), 'onToggle callback is called with true when toggling ON');
		});

		// TC-61809490: Turning OFF opens confirmation and on confirm calls onToggle with false
		// TC-61809557: Same scenario for Add Stakeholder form
		test('[test-id: 61809490, 61809557, 61809624, 61809653] turning toggle OFF opens a confirmation dialog and on confirm calls onToggle with false', async function (assert) {
			assert.expect(7);
			await renderComponent();

			assert.notOk(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal is not shown initially');

			await SEND_VERIFICATION_EMAIL_TOGGLE.toggle();
			await settled();
			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal appears after toggling OFF');
			assert.strictEqual(
				SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.title.trim(),
				this.intl.t('fs.status_page.subscribers.send_verification_email.confirmation_title'),
				'Modal title is "Add subscriber without verification"'
			);
			assert.ok(
				SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.text.includes(
					this.intl.t('fs.status_page.subscribers.send_verification_email.confirmation_description').trim()
				),
				'Modal shows "Subscriber will be added directly to the notification list"'
			);
			assert.notOk(
				SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.hasBoldGroupNote,
				'Individual subscriber modal does not show irreversible group warning'
			);

			await SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.confirm();
			await settled();

			assert.ok(
				this.onToggle.calledOnce,
				'onToggle callback is called once after confirm'
			);
			assert.ok(
				this.onToggle.calledWith(false),
				'onToggle is called with false after confirmation'
			);
		});

		// TC-61809491: Cancelling the OFF confirmation keeps toggle ON
		// TC-61809558: Same scenario for Add Stakeholder form
		test('[test-id: 61809491, 61809558, 61809630] cancelling the confirmation dialog keeps the toggle ON and does not call onToggle', async function (assert) {
			assert.expect(4);
			await renderComponent();

			await SEND_VERIFICATION_EMAIL_TOGGLE.toggle();
			await settled();

			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal appears after toggling OFF');

			await SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.cancel();
			await settled();

			assert.notOk(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal closes after cancel');
			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Toggle reverts to ON after cancel');
			assert.notOk(
				this.onToggle.called,
				'onToggle is NOT called when confirmation is cancelled'
			);
		});

		// ---------------------------------------------------------------------------
		// Group Model — FS-353563 (itom_sp_asm feature)
		// ---------------------------------------------------------------------------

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

			// TC-61825250 — toggle ON for group model: members added as unverified, group note shown in confirmation
			test('[test-id: 61825250, 61809634, 61809654, 61809670] turning toggle OFF for subscriber-group shows group note in confirmation dialog', async function (assert) {
				assert.expect(5);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'svg-1',
					name: 'Support Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					verification_required: true,
				});

				await render(hbs`
					<Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
						@model={{this.model}}
						@dataTestId="send-verification-email-toggle"
						@schema={{this.schema}}
						@fieldOptions={{hash onToggle=this.onToggle}} />
				`);

				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isVisible, 'Send verification toggle is visible for group model');

				await SEND_VERIFICATION_EMAIL_TOGGLE.toggle();
				await settled();

				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal appears for group model when toggling OFF');
				assert.strictEqual(
					SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.title.trim(),
					this.intl.t('fs.status_page.subscribers.send_verification_email.confirmation_title'),
					'Group modal title is "Add subscriber without verification"'
				);
				assert.ok(
					SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.text.includes(
						this.intl.t('fs.status_page.subscribers.send_verification_email.group_note')
					),
					'Group modal includes "This setting cannot be changed later" warning'
				);
				assert.ok(
					SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.hasBoldGroupNote,
					'Group irreversible warning is shown in bold'
				);
			});

			test('[test-id: 61825251, 61809632] verification toggle is ON by default for group model with verificationRequired=true', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'svg-2',
					name: 'Dev Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					verification_required: true,
				});

				await render(hbs`
					<Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
						@model={{this.model}}
						@dataTestId="send-verification-email-toggle"
						@schema={{this.schema}}
						@fieldOptions={{hash onToggle=this.onToggle}} />
				`);

				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isVisible, 'Send verification toggle is visible');
				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Toggle is ON (checked) for group model with verificationRequired=true');
			});

			test('[test-id: 61809633] verification toggle is ON by default for agent group model', async function (assert) {
				assert.expect(2);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.AGENT_GROUP,
					verificationRequired: true,
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.AGENT_GROUP],
				});

				await render(hbs`
					<Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
						@model={{this.model}}
						@dataTestId="send-verification-email-toggle"
						@schema={{this.schema}}
						@fieldOptions={{hash onToggle=this.onToggle}} />
				`);

				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isVisible, 'Send verification toggle is visible for agent group model');
				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Agent group verification toggle defaults to ON');
			});

			test('[test-id: 61809638] cancelling group verification confirmation aborts toggle change and does not call onToggle', async function (assert) {
				assert.expect(4);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'svg-cancel',
					name: 'Ops Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.AGENT_GROUP],
					verification_required: true,
				});

				await render(hbs`
					<Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
						@model={{this.model}}
						@dataTestId="send-verification-email-toggle"
						@schema={{this.schema}}
						@fieldOptions={{hash onToggle=this.onToggle}} />
				`);

				await SEND_VERIFICATION_EMAIL_TOGGLE.toggle();
				await settled();
				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal appears after toggling OFF for group');

				await SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.cancel();
				await settled();

				assert.notOk(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal closes after cancel');
				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Toggle remains ON after cancelling group confirmation');
				assert.notOk(this.onToggle.called, 'onToggle is not called — verification setting unchanged');
			});

			test('[test-id: 61825251] verification toggle is OFF by default for group model with verificationRequired=false', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'svg-3',
					name: 'Ops Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					verification_required: false,
				});

				await render(hbs`
					<Admin::StatusPage::Subscribers::Form::SendVerificationEmailToggle
						@model={{this.model}}
						@dataTestId="send-verification-email-toggle"
						@schema={{this.schema}}
						@fieldOptions={{hash onToggle=this.onToggle}} />
				`);

				assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.isVisible, 'Send verification toggle is visible');
				assert.notOk(SEND_VERIFICATION_EMAIL_TOGGLE.isChecked, 'Toggle is OFF for group model with verificationRequired=false');
			});
		});
	}
);
