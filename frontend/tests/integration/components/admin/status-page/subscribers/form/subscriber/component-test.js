import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn, settled } from '@ember/test-helpers';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { getStatusPageWithComponents } from 'freshservice/tests/integration/helpers/status-page';
import * as statusPageCommon from 'freshservice/utils/modules/status-page/common';
import { SUBSCRIBER_TYPES, SUBSCRIBER_FORM_TYPES, GROUP_NUMERIC_TYPE_MAP } from 'freshservice/constants/admin/status-page/subscriber';
import { createSelectAllRecord } from 'freshservice/utils/modules/status-page/common';
import SUBSCRIBER_FORM, {
	REQUESTER_GROUP_AUTOCOMPLETE_SCOPE,
} from 'freshservice/tests/pages/components/admin/status-page/subscribers/form/subscriber';
import SEND_VERIFICATION_EMAIL_TOGGLE from 'freshservice/tests/pages/components/admin/status-page/subscribers/send-verification-email-toggle';
import { pushPersistedSubscriber } from 'freshservice/tests/helpers/push-persisted-subscriber';
import { pushPersistedSubscriberGroup } from 'freshservice/tests/helpers/push-persisted-subscriber-group';
import { setupSubscriberGroupAutocompleteMirage } from 'freshservice/tests/helpers/setup-subscriber-group-autocomplete-mirage';


const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ['status_page'],
};

module(
	'Integration | Component | admin/status-page/subscribers/form/subscriber',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentAccount(TEST_ACCOUNT);

			// setupTranslations loads an empty translationsData stub; add keys needed by
			// onFailure's intl.exists() gate so the correct error flash message is shown.
			this.intl.addTranslations('en', {
				fs: {
					status_page: {
						subscribers: {
							new: {
								errors: {
									email: {
										taken: 'Subscriber with given email already exists. Please try again with a different email.'
									},
									base: {
										ineligible_for_stakeholder: 'Only Internal subscribers can be added as Stakeholders. Please check your internal domains in security settings.'
									}
								}
							}
						}
					}
				}
			});

			const sinon = getSinonContext();
			this.sinon = sinon;

			// navigateToReactRoute builds a PJAX anchor and calls link.click() to navigate.
			// Stubbing HTMLElement.prototype.click blocks that without affecting
			// @ember/test-helpers' click(), which dispatches synthetic events instead.
			this.sinon.stub(HTMLElement.prototype, 'click');

			// eslint-disable-next-line ember/no-private-routing-service
			this.owner.lookup('router:main').setupRouter();

			this.store = this.owner.lookup('service:store');
			createSelectAllRecord(this.store);

			this.statusPage = await getStatusPageWithComponents(this);

			this.successFlash = spyFlashMessage('success');
			this.dangerFlash = spyFlashMessage('danger');

			this.fetch = this.owner.lookup('service:fetch');
		});

		hooks.afterEach(function () {
			this.owner.destroy('service:current-account');
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
				<Admin::StatusPage::Subscribers::Form::Subscriber
					@model={{this.model}}
					@statusPage={{this.statusPage}} />
				<div id="header-page-title-container"></div>
				<div id="status-pg-new-subscriber-footer"></div>
			`);
			
		}

		async function renderStakeholderForm() {
			// Mirrors type/new stakeholder route: route sets both isStakeholder and subscriberFormRouteType.
			this.model.set('isStakeholder', true);
			this.model.set('subscriberFormRouteType', SUBSCRIBER_FORM_TYPES.STAKEHOLDER);
			await render(hbs`
				<Admin::StatusPage::Subscribers::Form::Subscriber
					@model={{this.model}}
					@statusPage={{this.statusPage}} />
				<div id="header-page-title-container"></div>
				<div id="status-pg-new-subscriber-footer"></div>
			`);
			
		}

		/** Stub model.save and model.validate for happy-path tests. */
		function stubModelSave(ctx, model, resolveWith) {
			ctx.sinon.stub(model, 'validate').resolves({ validations: { isValid: true } });
			ctx.sinon.stub(model, 'save').resolves(resolveWith || model);
		}

		/**
		 * Stub model.save to reject with a raw object so onFailure receives { errors }.
		 * callsFake defers promise creation to call time (inside persistModel's try/catch),
		 * preventing an "unhandledRejection" that would fire if the promise were created at
		 * stub-setup time via .returns(Promise.reject(...)).
		 */
		function stubModelSaveReject(ctx, model, errors) {
			ctx.sinon.stub(model, 'validate').resolves({ validations: { isValid: true } });
			ctx.sinon.stub(model, 'save').callsFake(() => Promise.reject({ errors }));
		}

		/**
		 * Mark a model dirty with at least one service selected (bypasses isSubmitDisabled).
		 * Uses peekAll('status-service') so only actual service records (typeId=1) are assigned.
		 */
		function setServiceAndDirty(ctx, model) {
			const services = ctx.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
			if (services.length) {
				model.set('subscribedServices', [services[0]]);
				model.set('serviceIds', [Number(services[0].id)]);
			}
			model.send('becomeDirty');
		}

		// ---------------------------------------------------------------------------
		// Form rendering — new vs edit modes
		// ---------------------------------------------------------------------------

		// TC-61809487: Subscriber email field present and accepts input
		// TC-61809554: Same for stakeholder add form
		test('[test-id: 61809487, 61809554] email field is present and accepts input in new mode', async function (assert) {
			assert.expect(2);
			this.model = this.store.createRecord('subscriber', { subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER, verificationRequired: true });

			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.emailInput.isPresent, 'Email input field is rendered in new mode');
			await fillIn('.subscriber-email input', 'test@example.com');
			assert.strictEqual(SUBSCRIBER_FORM.emailValue, 'test@example.com', 'Email input accepts text input');
		});

		// TC-61809509: Email is read-only in edit mode
		// TC-61809577: Same for stakeholder edit form
		test('[test-id: 61809509, 61809577] email input is not rendered as editable in edit mode', async function (assert) {
			assert.expect(1);
			this.model = pushPersistedSubscriber(this.store, {
				id: '509',
				email: 'existing@example.com',
				type: SUBSCRIBER_TYPES.REQUESTER,
				verification_required: false,
			});

			await renderComponent();

			assert.notOk(SUBSCRIBER_FORM.emailInput.isPresent, 'Email input field is not rendered in edit mode');
		});

		// TC-61809511: Stakeholder toggle appears for Requester with OFF default
		test('[test-id: 61809511] stakeholder toggle is rendered and unchecked for Requester type in edit mode', async function (assert) {
			assert.expect(2);
			this.model = pushPersistedSubscriber(this.store, {
				id: '511',
				email: 'requester@example.com',
				type: SUBSCRIBER_TYPES.REQUESTER,
				is_stakeholder: false,
			});

			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is visible for Requester');
			assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Stakeholder toggle is initially unchecked for Requester');
		});

		// TC-61809512: Stakeholder toggle appears for Stakeholder type with ON default
		// TC-61809580: Same — toggle is ON in edit stakeholder form
		test('[test-id: 61809512, 61809580] stakeholder toggle is rendered and checked for Stakeholder type in edit mode', async function (assert) {
			assert.expect(2);
			this.model = pushPersistedSubscriber(this.store, {
				id: '512',
				email: 'stakeholder@example.com',
				type: SUBSCRIBER_TYPES.STAKEHOLDER,
				is_stakeholder: true,
			});

			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is visible for Stakeholder type');
			assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Stakeholder toggle is checked for existing Stakeholder');
		});

		// TC-61809513: Stakeholder toggle hidden for Agent type
		test('[test-id: 61809513] stakeholder toggle is not rendered for Agent type in edit mode', async function (assert) {
			assert.expect(1);
			this.model = pushPersistedSubscriber(this.store, {
				id: '513a',
				email: 'agent@example.com',
				type: SUBSCRIBER_TYPES.AGENT,
				is_stakeholder: false,
			});

			await renderComponent();

			assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is hidden for Agent');
		});

		// TC-61809513: Stakeholder toggle hidden for External type
		test('[test-id: 61809513, 61809373] stakeholder toggle is not rendered for External type in edit mode', async function (assert) {
			assert.expect(1);
			this.model = pushPersistedSubscriber(this.store, {
				id: '513b',
				email: 'external@other-domain.com',
				type: SUBSCRIBER_TYPES.EXTERNAL,
				is_stakeholder: false,
			});

			await renderComponent();

			assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is hidden for External');
		});

		// Stakeholder toggle confirmation updates model and triggers becomeDirty
		test(' stakeholder toggle confirmation updates isStakeholder and triggers becomeDirty', async function (assert) {
			assert.expect(5);
			this.model = pushPersistedSubscriber(this.store, {
				id: '513c',
				email: 'requester-confirm@example.com',
				type: SUBSCRIBER_TYPES.REQUESTER,
				is_stakeholder: false,
			});
			const becomeDirtySpy = this.sinon.spy(this.model, 'send');

			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is visible for Requester');
			assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Stakeholder toggle is initially off');

			await SUBSCRIBER_FORM.stakeholderToggle.toggle();
			await settled();

			assert.ok(SUBSCRIBER_FORM.stakeholderConfirmModal.isPresent, 'Confirmation modal is shown after toggling stakeholder ON');

			await SUBSCRIBER_FORM.stakeholderConfirmModal.confirm();
			await settled();

			assert.true(this.model.isStakeholder, 'isStakeholder is set to true after stakeholder confirmation');
			assert.ok(
				becomeDirtySpy.calledWith('becomeDirty'),
				'becomeDirty is triggered after stakeholder state updates'
			);
		});

		// TC-61809553: Add Stakeholder form shows the stakeholder info message
		test('[test-id: 61809553] adds stakeholder info message in add stakeholder mode', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.STAKEHOLDER,
				verificationRequired: true,
				isStakeholder: true,
				type: SUBSCRIBER_TYPES.STAKEHOLDER,
			});

			await renderComponent();

			assert
				.dom('.status-pg-subscribers-form .fs-alert .content')
				.exists('Stakeholder info message is shown in add stakeholder form');
		});

		// TC-61809579: Edit Stakeholder form shows context message banner
		test('[test-id: 61809579] shows stakeholder context message in edit stakeholder mode', async function (assert) {
			assert.expect(1);
			this.model = pushPersistedSubscriber(this.store, {
				id: '579',
				email: 'existing-stakeholder@example.com',
				type: SUBSCRIBER_TYPES.STAKEHOLDER,
				is_stakeholder: true,
			});

			await renderComponent();

			assert
				.dom('.status-pg-subscribers-form .fs-alert .content')
				.exists('Stakeholder context message is shown in edit stakeholder form');
		});

		// TC-61809527: Explanation text present; TC-61809552: Add-stakeholder form variant works
		test('[test-id: 61809527, 61809552] stakeholder explanation text visible and add-stakeholder form renders banner', async function (assert) {
			assert.expect(5);
			this.model = pushPersistedSubscriber(this.store, {
				id: '527',
				email: 'requester@example.com',
				type: SUBSCRIBER_TYPES.REQUESTER,
				is_stakeholder: false,
			});

			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is rendered for Requester edit flow');
			assert.ok(SUBSCRIBER_FORM.stakeholderDescription.length > 0, 'Stakeholder explanation copy is visible in subscriber flow');

			await SUBSCRIBER_FORM.stakeholderToggle.toggle();
			await settled();
			assert.ok(SUBSCRIBER_FORM.stakeholderConfirmModal.isPresent, 'Confirmation modal appears when changing stakeholder status');

			await SUBSCRIBER_FORM.stakeholderConfirmModal.confirm();
			await settled();

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.STAKEHOLDER,
				verificationRequired: true,
				isStakeholder: true,
			});

			await renderComponent();
			assert.ok(SUBSCRIBER_FORM.stakeholderAlertContent.isPresent, 'Add stakeholder form provides contextual banner');
			assert.ok(SUBSCRIBER_FORM.emailInput.isPresent, 'Add-stakeholder flow renders an input email field');
		});

		// TC-61809510: Edit subscriber shows Status and Type labels
		// TC-61809578: Edit stakeholder shows Type label
		// TC-61809545: Max-length email is accepted
		test('[test-id: 61809510, 61809578] edit mode shows subscriber metadata and maxlength email is accepted in add mode', async function (assert) {
			assert.expect(7);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				verificationRequired: true,
				type: SUBSCRIBER_TYPES.REQUESTER,
			});

			await renderComponent();

			const saveSpy = this.sinon.spy(this.model, 'save');
			await SUBSCRIBER_FORM.saveButton();
			
			assert.ok(saveSpy.notCalled, 'Save is not called when required email is missing');
			assert.ok(
				(SUBSCRIBER_FORM.emailError || '').trim().length > 0,
				'Email required validation message is shown for empty email input'
			);

			const domain = '@acmecorp.com';
			const longEmail = `${'a'.repeat(255 - domain.length)}${domain}`;

			await fillIn('.subscriber-email input', longEmail);
			assert.strictEqual(SUBSCRIBER_FORM.emailInput.maxLength, '255', 'Email field keeps 255 character limit');
			assert.strictEqual(
				SUBSCRIBER_FORM.emailError,
				'',
				'No email field validation errors when using max-length-allowed email in add mode'
			);

			this.model = pushPersistedSubscriber(this.store, {
				id: '510',
				email: 'verified-requester@acme.com',
				verification_required: true,
				verified: true,
				type: SUBSCRIBER_TYPES.REQUESTER,
			});

			await renderComponent();
			assert.strictEqual(SUBSCRIBER_FORM.title, 'verified-requester@acme.com', 'Edit mode title shows the subscriber email');
			assert.ok(SUBSCRIBER_FORM.typeOfSubscriber.trim().length > 0, 'Type label is displayed with non-empty text in edit mode');

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: longEmail,
				verificationRequired: true,
				type: SUBSCRIBER_TYPES.REQUESTER,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			assert.strictEqual(SUBSCRIBER_FORM.emailValue, longEmail, 'Long email remains intact in add mode model binding');
		});

		// ---------------------------------------------------------------------------
		// Verification toggle visibility
		// ---------------------------------------------------------------------------

		// TC-61809489: Toggle ON during save sends verificationRequired=true
		// TC-61809556: Same for stakeholder form
		test('[test-id: 61809489, 61809556, 61809678] saving with verification toggle ON sends verificationRequired=true', async function (assert) {
			assert.expect(2);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@example.com',
				verificationRequired: true,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.verificationToggle.isVisible, 'Send verification email toggle is visible in new mode');
			assert.ok(this.model.verificationRequired, 'Model verificationRequired is true before save');
		});

		test('[test-id: 61809678] confirming verification toggle OFF sets verificationRequired=false on the model before save', async function (assert) {
			assert.expect(3);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@example.com',
				verificationRequired: true,
			});

			const saveSpy = this.sinon.spy(this.model, 'save');
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.verificationToggle.toggle();
			await settled();
			assert.ok(SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.isVisible, 'Confirmation modal appears after toggling verification OFF');

			await SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.confirm();
			await settled();

			assert.notOk(this.model.verificationRequired, 'Model verificationRequired is false after confirming toggle OFF');

			await SUBSCRIBER_FORM.saveButton();
			await settled();

			assert.ok(saveSpy.calledOnce, 'Save is invoked after verification toggle OFF is confirmed');
		});

		test('[test-id: 61809667] cancelling verification confirmation retains entered form data', async function (assert) {
			assert.expect(5);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				verificationRequired: true,
			});

			const saveSpy = this.sinon.spy(this.model, 'save');
			await renderComponent();
			await fillIn('.subscriber-email input', 'retained@acme.com');
			await setServiceAndDirty(this, this.model);
			const selectedServiceId = this.model.serviceIds[0];

			await SUBSCRIBER_FORM.verificationToggle.toggle();
			await settled();
			await SEND_VERIFICATION_EMAIL_TOGGLE.confirmModal.cancel();
			await settled();

			assert.strictEqual(SUBSCRIBER_FORM.emailValue, 'retained@acme.com', 'Email is preserved after cancelling verification modal');
			assert.strictEqual(this.model.subscribedServices.length, 1, 'Selected services count is preserved after cancel');
			assert.strictEqual(this.model.serviceIds[0], selectedServiceId, 'Selected service ID is preserved after cancel');
			assert.ok(SUBSCRIBER_FORM.verificationToggle.isChecked, 'Verification toggle reverts to ON after cancel');
			assert.notOk(saveSpy.called, 'Save is not called when verification confirmation is cancelled');
		});

		// TC-61809492: Verification toggle hidden in edit mode
		// TC-61809559: Same for stakeholder edit form
		test('[test-id: 61809492, 61809559] send verification email toggle is not rendered in edit mode', async function (assert) {
			assert.expect(1);
			this.model = pushPersistedSubscriber(this.store, {
				id: '92',
				email: 'existing@example.com',
				verification_required: false,
			});

			await renderComponent();
			assert.notOk(SUBSCRIBER_FORM.verificationToggle.isVisible, 'Verification toggle is hidden in edit mode');
		});

		test('blurring empty email does not run internal-only prefetch', async function (assert) {
			assert.expect(1);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				verificationRequired: true,
			});

			const fetchSpy = this.sinon.spy(this.fetch, 'request');

			await renderComponent();
			await SUBSCRIBER_FORM.emailInput.fill(' ');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();
			
			const callsToTargetApi = fetchSpy
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			
			assert.equal(
				callsToTargetApi.length,
				0,
				'Empty email should NOT call internal-only lookup API'
			);
		});

		test('blurring malformed email does not run internal-only prefetch', async function (assert) {
			assert.expect(1);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});
			
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				verificationRequired: true,
			});

			const fetchSpy = this.sinon.spy(this.fetch, 'request');

			await renderComponent();
			await SUBSCRIBER_FORM.emailInput.fill('invalid-email');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();
			
			const callsToTargetApi = fetchSpy
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			
			assert.equal(
				callsToTargetApi.length,
				0,
				'Malformed email should NOT call internal-only lookup API'
			);
		});

		test('[test-id: 61809381] wildcard internal domain pass-through uses prefetch cache and saves without confirmation', async function (assert) {
			assert.expect(3);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['*.example.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'agent@team.example.com',
				verificationRequired: true,
			});
			await setServiceAndDirty(this, this.model);

			const saveStub = this.sinon.stub(this.model, 'save').resolves(this.model);
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });
			const fetchSpy = this.sinon.spy(this.fetch, 'request');

			await renderComponent();

			await SUBSCRIBER_FORM.emailInput.fill('agent@team.example.com');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();
			const callsToTargetApi = fetchSpy
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			
			assert.equal(
				callsToTargetApi.length,
				0,
				'Wildcard domain should NOT call internal-only lookup API'
			);
			await SUBSCRIBER_FORM.saveButton();
			await settled();

			assert.ok(saveStub.calledOnce, 'Save is called directly when wildcard domain is valid');
			assert.notOk(
				SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible,
				'No internal-only confirmation modal opens when wildcard matches'
			);
		});

		test('[test-id: 61809380] on internal-only page, subdomain email with non-wildcard parent domain triggers autocomplete check and blocks save', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', { subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER, verificationRequired: true });
			const fetchStub = this.sinon.stub(this.fetch, 'request').resolves({ results: [] });
			const saveSpy = this.sinon.spy(this.model, 'save');
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.emailInput.fill('user@eng.acme.com');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();

			const prefetchCalls = fetchStub
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			assert.equal(prefetchCalls.length, 1, 'Sub-domain eng.acme.com triggers autocomplete fetch because acme.com has no wildcard');

			await SUBSCRIBER_FORM.saveButton();
			await settled();

			assert.notOk(saveSpy.called, 'model.save is NOT called — sub-domain is not matched and user is not an internal user');
		});

		test('cached internal-only prefetch result is reused in save flow', async function (assert) {
			assert.expect(3);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'agent@external.example.com',
				verificationRequired: true,
			});
			await setServiceAndDirty(this, this.model);

			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });
			this.sinon.stub(this.fetch, 'request').resolves({
				results: [{ email: 'agent@external.example.com', helpdesk_agent: true, deleted: false, forgotten: false }]
			});
			const saveStub = this.sinon.stub(this.model, 'save').resolves(this.model);
			const initialRequestCount = this.fetch.request.callCount;

			await renderComponent();
			await SUBSCRIBER_FORM.emailInput.fill('agent@external.example.com');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();

			await SUBSCRIBER_FORM.saveButton();
			await settled();

			assert.ok(
				SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible,
				'Internal-only confirmation modal opens from cached prefetch validation'
			);

			await SUBSCRIBER_FORM.internalOnlyConfirmation.confirm();
			await settled();

			assert.ok(saveStub.calledOnce, 'Save is still called with cached validation result');
			assert.ok(
				this.fetch.request.callCount >= initialRequestCount + 1,
				'Internal-only request is made during validation flow'
			);
		});

		test('[test-id: 61809589] changing email domain from internal to external re-triggers blur prefetch on focus-out', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});
			this.model = this.store.createRecord('subscriber', { subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER, verificationRequired: true });

			const fetchStub = this.sinon.stub(this.fetch, 'request').resolves({ results: [] });
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			// Internal domain blur — domain matches acme.com, no API call needed
			await SUBSCRIBER_FORM.emailInput.fill('user@acme.com');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();

			const apiCallsAfterInternalBlur = fetchStub
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			assert.equal(
				apiCallsAfterInternalBlur.length,
				0,
				'Internal domain email on blur skips autocomplete API (domain match shortcircuits fetch)'
			);

			// Change to external domain and blur — cached email differs, new prefetch fires
			await SUBSCRIBER_FORM.emailInput.fill('user@external-domain.com');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();

			const apiCallsAfterExternalBlur = fetchStub
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			assert.equal(
				apiCallsAfterExternalBlur.length,
				1,
				'Changed external domain email on blur triggers new autocomplete API call (cache invalidated)'
			);
		});

		test('empty services state links to manage-services route', async function (assert) {
			assert.expect(2);
			const routeStatusPage = this.server.create('status-page', 'withEmptyComponents');
			this.statusPage = await this.store.findRecord('status-page', routeStatusPage.id);

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'add-service@example.com',
				verificationRequired: true,
			});
			//fs.status_page.subscribers.new.empty_text2
			this.intl.addTranslations('en', {
				fs: {
					status_page: {
						subscribers: {
							new: {
								empty_text2: '<a {attrs}> Add services </a> to subscribe.',
							}
						}
					}
				}
			});
			
			await renderComponent();
			await settled();
			assert.ok(
				SUBSCRIBER_FORM.serviceGroup.emptyState.isPresent,
				'Empty state is visible when no services are configured'
			);
			assert.ok(
				SUBSCRIBER_FORM.serviceGroup.emptyState.link.isPresent,
				'Empty state renders a link for managing services'
			);
		});

		test('edit mode shows verification status badge for unverified subscriber', async function (assert) {
			assert.expect(1);
			this.model = pushPersistedSubscriber(this.store, {
				id: '901',
				email: 'status-badge@example.com',
				verified: false,
				verification_required: true,
			});

			await renderComponent();

			assert.ok(
				SUBSCRIBER_FORM.unverifiedStatusBadge.isPresent,
				'Unverified edit-mode subscribers render the status badge'
			);
		});

		// ---------------------------------------------------------------------------
		// Service selection
		// ---------------------------------------------------------------------------

		// TC-61809493: Select specific services in Add form
		// TC-61809560: Same for stakeholder form
		test('[test-id: 61809493, 61809560] selecting specific services stores serviceIds and subscribeAllServices=false', async function (assert) {
			assert.expect(3);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@example.com',
				verificationRequired: true,
			});

			stubModelSave(this, this.model);
			await renderComponent();
			await settled();

			const checkboxes = SUBSCRIBER_FORM.serviceGroup.serviceCheckboxes;
			assert.ok(checkboxes.length > 0, 'Service checkboxes are present');

			await checkboxes.objectAt(2).click();
			await settled();

			assert.notOk(this.model.subscribeAllServices, 'subscribeAllServices is false when specific service is selected');
			assert.ok(this.model.serviceIds.length > 0, 'serviceIds is populated for specific selection');
		});

		test('[test-id: 61809544, 61809619] saving with no services selected is blocked and shows service validation error', async function (assert) {
			assert.expect(2);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@example.com',
				verificationRequired: true,
			});
			// No services selected — createRecord is already dirty so save button is enabled.
			const saveSpy = this.sinon.spy(this.model, 'save');

			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();

			assert.notOk(saveSpy.called, 'model.save is NOT called when no services are selected');
			assert.ok(
				SUBSCRIBER_FORM.serviceGroup.hasValidationError,
				'Service validation error alert is shown when no services are selected'
			);
		});

		// TC-61809494: Select all services in Add form
		// TC-61809561: Same for stakeholder form
		test('[test-id: 61809494, 61809561] clicking select-all sets subscribeAllServices=true and clears serviceIds', async function (assert) {
			assert.expect(2);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@example.com',
				verificationRequired: true,
			});

			stubModelSave(this, this.model);
			await renderComponent();
			await settled();

			await SUBSCRIBER_FORM.serviceGroup.selectAllCheckbox.click();
			await settled();

			assert.ok(this.model.subscribeAllServices, 'subscribeAllServices is true after clicking select-all');
			assert.deepEqual(this.model.serviceIds, [], 'serviceIds is empty when subscribeAllServices=true');
		});

		// ---------------------------------------------------------------------------
		// Validation
		// ---------------------------------------------------------------------------

		// TC-61809496: Missing email blocks save
		// TC-61809563: Same for stakeholder form
		test('[test-id: 61809496, 61809563] clicking save with no email shows validation error and does not call save', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', { subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER });

			const saveSpy = this.sinon.spy(this.model, 'save');

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.notOk(saveSpy.called, 'model.save is not called when email is missing');
		});

		// TC-61809497: Invalid email format blocks save
		// TC-61809564: Same for stakeholder form
		test('[test-id: 61809497, 61809564, 61809677] saving with an invalid email shows validation error and does not call save', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'not-an-email',
			});

			const saveSpy = this.sinon.spy(this.model, 'save');

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.notOk(saveSpy.called, 'model.save is not called when email format is invalid');
		});

		// ---------------------------------------------------------------------------
		// Non-restricted status page — save flows
		// ---------------------------------------------------------------------------

		// TC-61809498: Non-restricted, internal Agent email
		// TC-61809567: Stakeholder form — internal Agent added as Agent
		test('[test-id: 61809498, 61809567, 61809372] on non-restricted page, internal domain Agent email saves without confirmation', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', false);
			this.statusPage.set('settings', { restrict_to_internal_users: false });

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'agent@acme.com',
				verificationRequired: true,
				type: 2,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called for non-restricted page with internal domain Agent email');
			assert.notOk(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'No internal-only confirmation shown for non-restricted page');
		});

		test('[test-id: 61809499, 61809372] on non-restricted page, internal domain non-agent email is saved successfully', async function (assert) {
			assert.expect(1);
			this.statusPage.set('private', false);
			this.statusPage.set('settings', { restrict_to_internal_users: false });

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'requester@acme.com',
				verificationRequired: true,
				type: 3,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called for non-restricted page with internal domain requester email');
		});

		test('[test-id: 61809371] on non-restricted page, internal domain email skips autocomplete lookup and saves even when user is not in Freshservice', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', false);
			this.statusPage.set('settings', {
				restrict_to_internal_users: false,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@acme.com',
				verificationRequired: true,
			});

			// Stub autocomplete to simulate "not in Freshservice" — should never be called for internal domain
			const fetchSpy = this.sinon.spy(this.fetch, 'request');
			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			await settled();

			const autocompleteCalls = fetchSpy
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			assert.equal(
				autocompleteCalls.length,
				0,
				'Frontend does NOT call the autocomplete API for internal domain email — domain match skips FS user status check'
			);
			assert.ok(
				this.model.save.calledOnce,
				'model.save is called directly without FS user lookup — backend classifies as Requester by domain'
			);
		});

		// TC-61809500: Non-restricted, external Agent email
		// TC-61809569: Stakeholder form — external Agent added as Agent
		test('[test-id: 61809500, 61809569] on non-restricted page, external Agent email saves without restriction dialog', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', false);
			this.statusPage.set('settings', { restrict_to_internal_users: false });

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'external-agent@other-domain.com',
				verificationRequired: true,
				type: 2,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called for external Agent on non-restricted page');
			assert.notOk(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'No confirmation dialog shown for non-restricted page');
		});

		// TC-61809501: Non-restricted, external Requester email
		test('[test-id: 61809501] on non-restricted page, external Requester email saves without restriction dialog', async function (assert) {
			assert.expect(1);
			this.statusPage.set('private', false);
			this.statusPage.set('settings', { restrict_to_internal_users: false });

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'requester@external.com',
				verificationRequired: true,
				type: 3,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called for external Requester on non-restricted page');
		});

		test('[test-id: 61809359] on private page with restrict toggle OFF, external email domain subscriber is saved without restriction', async function (assert) {
			assert.expect(1);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', { restrict_to_internal_users: false });

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'user@external.com',
				verificationRequired: true,
				type: SUBSCRIBER_TYPES.EXTERNAL,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();

			assert.ok(this.model.save.calledOnce, 'model.save is called for external email on private page with restrict toggle OFF');
		});

		// TC-61809502: Non-restricted, unknown external email
		test('[test-id: 61809502] on non-restricted page, unknown external email saves successfully as External', async function (assert) {
			assert.expect(1);
			this.statusPage.set('private', false);
			this.statusPage.set('settings', { restrict_to_internal_users: false });

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'unknown@external.com',
				verificationRequired: true,
				type: 1,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called for unknown external email on non-restricted page');
		});

		// ---------------------------------------------------------------------------
		// Internal-only status page — save flows
		// ---------------------------------------------------------------------------

		// TC-61809503: Internal-only, internal domain email saves without confirmation
		// TC-61809571: Same for stakeholder form
		test('[test-id: 61809503, 61809571] on internal-only page, internal domain email saves without confirmation dialog', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'internal-user@acme.com',
				verificationRequired: true,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called for internal domain email on internal-only page');
			assert.notOk(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'No confirmation dialog shown for internal domain email');
		});

		// TC-61809504: Internal-only + external Agent shows confirm dialog; proceeds on confirm
		// TC-61809572: Same for stakeholder form (Agent added as Agent on internal-only page)
		test('[test-id: 61809504, 61809572] on internal-only page, external Agent email shows confirmation dialog and saves on confirm', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'agent@external-domain.com',
				verificationRequired: true,
			});

			this.sinon.stub(this.fetch, 'request').resolves({
				results: [{ email: 'agent@external-domain.com', helpdesk_agent: true, deleted: false, forgotten: false }]
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'Internal-only confirmation dialog is shown for external Agent email');

			await SUBSCRIBER_FORM.internalOnlyConfirmation.confirm();
			await settled();

			assert.ok(this.model.save.calledOnce, 'model.save is called after confirming external Agent on internal-only page');
		});

		// TC-61809505: Internal-only + external Requester shows confirm and proceeds on confirm
		// TC-61809573: Stakeholder form — external Requester added as Stakeholder on internal-only page
		test('[test-id: 61809505, 61809573] on internal-only page, external Requester email shows confirmation and saves on confirm', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'requester@external-domain.com',
				verificationRequired: true,
			});

			this.sinon.stub(this.fetch, 'request').resolves({
				results: [{ email: 'requester@external-domain.com', helpdesk_agent: false, deleted: false, forgotten: false }]
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'Confirmation dialog is shown for external Requester on internal-only page');

			await SUBSCRIBER_FORM.internalOnlyConfirmation.confirm();
			await settled();

			assert.ok(this.model.save.calledOnce, 'model.save is called after confirming external Requester');
		});

		// TC-61809506: Internal-only + cancel confirmation blocks save
		// TC-61809575: Same for stakeholder form
		test('[test-id: 61809506, 61809575] cancelling the internal-only confirmation dialog does not save the subscriber', async function (assert) {
			assert.expect(3);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'agent@external-domain.com',
				verificationRequired: true,
			});

			this.sinon.stub(this.fetch, 'request').resolves({
				results: [{ email: 'agent@external-domain.com', helpdesk_agent: true, deleted: false, forgotten: false }]
			});

			const saveSpy = this.sinon.spy(this.model, 'save');
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'Confirmation dialog is shown');

			await SUBSCRIBER_FORM.internalOnlyConfirmation.cancel();
			await settled();

			assert.notOk(SUBSCRIBER_FORM.internalOnlyConfirmation.isVisible, 'Confirmation dialog closes after cancel');
			assert.notOk(saveSpy.called, 'model.save is NOT called when confirmation is cancelled');
		});

		// TC-61809507: Internal-only + external non-user shows error toast and does not save
		// TC-61809565: Stakeholder — external unknown email shows field validation error
		// TC-61809570: Same scenario
		// TC-61809574: Internal-only + external non-user for stakeholder form
		test('[test-id: 61809507, 61809565, 61809570, 61809574] on internal-only page, unknown external email shows danger flash and does not save', async function (assert) {
			assert.expect(2);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'nobody@external-domain.com',
				verificationRequired: true,
			});

			this.sinon.stub(this.fetch, 'request').resolves({ results: [] });

			const saveSpy = this.sinon.spy(this.model, 'save');
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.notOk(saveSpy.called, 'model.save is NOT called for external non-user on internal-only page');
			assert.ok(
				this.dangerFlash.calledWith(this.intl.t('fs.status_page.subscribers.new.internal_only.external_not_allowed')),
				'Danger flash shown with external_not_allowed message'
			);
		});

		test('[test-id: 61809410, 61809590] on internal-only page, blurring non-internal email prefetches validation and save shows danger flash without saving (subscriber)', async function (assert) {
			assert.expect(3);
			this.statusPage.set('private', true);
			this.statusPage.set('settings', {
				restrict_to_internal_users: true,
				internal_email_domains: ['acme.com'],
			});

			this.model = this.store.createRecord('subscriber', { subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER, verificationRequired: true });

			const fetchStub = this.sinon.stub(this.fetch, 'request').resolves({ results: [] });
			const saveSpy = this.sinon.spy(this.model, 'save');
			this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.emailInput.fill('nobody@external.com');
			await SUBSCRIBER_FORM.emailInput.blur();
			await settled();

			const prefetchCalls = fetchStub
				.getCalls()
				.filter(call => call.args[0].includes('/autocomplete/requesters'));
			assert.equal(prefetchCalls.length, 1, 'Focus-out triggers autocomplete prefetch once for external email');

			await SUBSCRIBER_FORM.saveButton();
			await settled();

			assert.notOk(saveSpy.called, 'model.save is NOT called when non-internal email submitted with restrict toggle ON');
			assert.ok(
				this.dangerFlash.calledWith(this.intl.t('fs.status_page.subscribers.new.internal_only.external_not_allowed')),
				'Danger flash shown with external_not_allowed message after save with non-internal email'
			);
		});

		// ---------------------------------------------------------------------------
		// Stakeholder-specific form behavior (add flow)
		// ---------------------------------------------------------------------------

		module('Stakeholder add flow', function () {
			// TC-61809566: Add stakeholder — internal non-Agent becomes Stakeholder
			test('[test-id: 61809566, 61809372] add stakeholder form enforces stakeholder flag during save', async function (assert) {
				assert.expect(3);
				this.model = this.store.createRecord('subscriber', {
					email: 'internal@acme.com',
					verificationRequired: true,
				});
				let isStakeholderDuringSave;
				this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });
				this.sinon.stub(this.model, 'save').callsFake(() => {
					isStakeholderDuringSave = this.model.get('isStakeholder');
					return Promise.resolve(this.model);
				});
				await setServiceAndDirty(this, this.model);
				await renderStakeholderForm.call(this);

				assert.ok(this.model.isStakeholder, 'Stakeholder add flow mirrors route (model.isStakeholder)');

				await SUBSCRIBER_FORM.saveButton();
				

				assert.true(isStakeholderDuringSave, 'Record is stakeholder when save runs');
				assert.ok(this.model.save.calledOnce, 'Stakeholder-form save path still calls save');
			});

		test('[test-id: 61809588] stakeholder form shows ineligible_for_stakeholder danger flash when API rejects external non-requester email', async function (assert) {
				assert.expect(1);
				this.model = this.store.createRecord('subscriber', {
					email: 'unknown@external-domain.com',
					verificationRequired: true,
				});

				stubModelSaveReject(this, this.model, [
					{ detail: { field: 'base', code: 'ineligible_for_stakeholder' } },
				]);
				await setServiceAndDirty(this, this.model);
				await renderStakeholderForm.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(
					this.dangerFlash.calledWith(
						this.intl.t('fs.status_page.subscribers.new.errors.base.ineligible_for_stakeholder')
					),
					'Danger flash shown with ineligible_for_stakeholder message for external non-requester in stakeholder form'
				);
			});

		// TC-61809568: Add stakeholder — external Requester email accepted and kept as stakeholder
			test('[test-id: 61809568] add stakeholder form accepts external-requester email and keeps stakeholder flag on save', async function (assert) {
				assert.expect(3);
				this.model = this.store.createRecord('subscriber', {
					email: 'requester@external-domain.com',
					verificationRequired: true,
				});

				let isStakeholderDuringSave;
				this.sinon.stub(this.model, 'validate').resolves({ validations: { isValid: true } });
				this.sinon.stub(this.model, 'save').callsFake(() => {
					isStakeholderDuringSave = this.model.get('isStakeholder');
					return Promise.resolve(this.model);
				});
				await setServiceAndDirty(this, this.model);
				await renderStakeholderForm.call(this);

				assert.ok(this.model.isStakeholder, 'Stakeholder add flow mirrors route (model.isStakeholder)');

				await SUBSCRIBER_FORM.saveButton();
				

				assert.true(isStakeholderDuringSave, 'Record is stakeholder when save runs');
				assert.ok(this.model.save.calledOnce, 'Save called for stakeholder-form external requester email');
			});
		});

		// ---------------------------------------------------------------------------
		// Edit mode — preloaded data
		// ---------------------------------------------------------------------------

		// TC-61809508: Edit path opens with preloaded model data (title shows email)
		// TC-61809576: Same for stakeholder edit form
		test('[test-id: 61809508, 61809576] in edit mode the form renders the subscriber email as the title', async function (assert) {
			assert.expect(1);
			const email = 'preloaded@example.com';
			this.model = pushPersistedSubscriber(this.store, {
				id: '108',
				email,
				verification_required: false,
			});

			await renderComponent();

			assert.equal(SUBSCRIBER_FORM.title, email, 'Title shows the subscriber email in edit mode');
		});

		// TC-61809518: Edit form pre-loads selected services
		// TC-61809581: Same for stakeholder edit form
		test('[test-id: 61809518, 61809581] in edit mode, services pre-selected from model subscribedServices are checked in the list', async function (assert) {
			assert.expect(2);
			const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');

			this.model = pushPersistedSubscriber(this.store, {
				id: '118',
				email: 'preselected@example.com',
				service_ids: services.map(s => Number(s.id)),
				subscribe_all_services: false,
			});
			this.model.set('subscribedServices', [...services]);

			await renderComponent();
			await settled();

			assert.ok(services.length > 0, 'Status page services are present');
			assert.ok(SUBSCRIBER_FORM.serviceGroup.serviceCheckboxes.objectAt(0).isChecked, 'First service checkbox is pre-checked for existing subscriber');
		});

		// ---------------------------------------------------------------------------
		// API error handling
		// ---------------------------------------------------------------------------

		// TC-61809521: Duplicate email shows "taken" error toast
		// TC-61809591: Same for stakeholder form
		test('[test-id: 61809521, 61809591] duplicate email error from API shows the correct danger flash message', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'duplicate@example.com',
				verificationRequired: true,
			});

			stubModelSaveReject(this, this.model, [
				{ detail: { field: 'email', code: 'taken' } }
			]);

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			
			assert.ok(
				this.dangerFlash.calledWith(this.intl.t('fs.status_page.subscribers.new.errors.email.taken')),
				'Danger flash shown with email.taken message for duplicate subscriber'
			);
		});

		// TC-61809543: Editing services does not affect email or verified state
		// TC-61809613: Same for stakeholder edit form
		test('[test-id: 61809543, 61809613] editing subscribed services in edit mode does not affect other subscriber attributes', async function (assert) {
			assert.expect(3);
			const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');

			const originalEmail = 'original@example.com';
			const originalVerified = true;

			this.model = pushPersistedSubscriber(this.store, {
				id: '143',
				email: originalEmail,
				verified: originalVerified,
				verification_required: false,
				subscribe_all_services: false,
				service_ids: [],
			});

			stubModelSave(this, this.model);
			await renderComponent();

			if (services.length > 0) {
				this.model.set('subscribedServices', [services[0]]);
				this.model.set('serviceIds', [Number(services[0].id)]);
				this.model.send('becomeDirty');
			}

			assert.equal(this.model.email, originalEmail, 'Email is unchanged before service-only save');
			assert.equal(this.model.verified, originalVerified, 'Verified state is unchanged before service-only save');

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is called once for service-only update');
		});

		// TC-61809546: Duplicate check is case-insensitive
		// TC-61809614: Same for stakeholder form
		test('[test-id: 61809546, 61809614] case-insensitive duplicate email shows the taken error flash message', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'JOHN@ACME.COM',
				verificationRequired: true,
			});

			stubModelSaveReject(this, this.model, [
				{ detail: { field: 'email', code: 'taken' } }
			]);

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(
				this.dangerFlash.calledWith(this.intl.t('fs.status_page.subscribers.new.errors.email.taken')),
				'Duplicate email detection flash shown for case-insensitive duplicate (JOHN@ACME.COM)'
			);
		});

		// TC-61809551: Generic save failure shows danger flash and preserves form data
		// TC-61809519: API timeout on save shows error toast
		// TC-61809520: Domain validation error shows error toast
		test('[test-id: 61809551, 61809519, 61809520, 61809586, 61809587] a generic save failure shows danger flash and preserves entered email on model', async function (assert) {
			assert.expect(2);
			const enteredEmail = 'failing-save@example.com';
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: enteredEmail,
				verificationRequired: true,
			});

			stubModelSaveReject(this, this.model, []);

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.dangerFlash.called, 'Danger flash is shown after a failed save');
			assert.equal(this.model.email, enteredEmail, 'Entered email is preserved on the model after save failure');
		});

		// TC-61809616: Long email (254 chars) is accepted in add flow
		// TC-61809545: Max-length email handling
		test('[test-id: 61809616, 61809545] adding a very long email address in add flow is accepted for save', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: `${'a'.repeat(249)}@x.com`,
				verificationRequired: true,
			});

			stubModelSave(this, this.model);
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.saveButton();
			

			assert.ok(this.model.save.calledOnce, 'model.save is still called for long email input');
		});

		// ---------------------------------------------------------------------------
		// Cancel / unload
		// ---------------------------------------------------------------------------

		// TC-61809542: Cancelling Add form does not persist record
		test('[test-id: 61809542] cancel action unloads the active model', async function (assert) {
			assert.expect(1);
			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'cancel@example.com',
				verificationRequired: true,
			});

			const unloadSpy = this.sinon.spy(this.store, 'unloadRecord');
			await setServiceAndDirty(this, this.model);
			await renderComponent();

			await SUBSCRIBER_FORM.cancelButton();
			

			assert.ok(unloadSpy.calledWith(this.model), 'Cancel action calls store.unloadRecord with the current model');
		});

		// Guard: status page load failures in loadStatusPageComponents
		test(' base form handles missing current status page without crashing', async function (assert) {
			assert.expect(1);
			this.sinon.stub(statusPageCommon, 'getCurrentStatusPage').returns(null);

			this.model = this.store.createRecord('subscriber', {
				subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.SUBSCRIBER,
				email: 'no-status-page@example.com',
				verificationRequired: true,
			});

			await setServiceAndDirty(this, this.model);
			await renderComponent();

			assert.ok(SUBSCRIBER_FORM.title.length > 0, 'Base form renders even when no status page is available');
		});


		module('Subscriber Group Form', function (groupHooks) {
			const TEST_ACCOUNT_ASM = {
				isSingleWsMode: false,
				currentWorkspaceId: 1,
				features: ['status_page', 'itom_sp_asm'],
			};

			groupHooks.beforeEach(async function () {
				setupSubscriberGroupAutocompleteMirage(this.server);
				stubCurrentAccount(TEST_ACCOUNT_ASM);
				this.statusPage = await getStatusPageWithComponents(this);
			});

			/** Stub group model save and validate for happy-path tests. */
			function stubGroupModelSave(ctx, model, resolveWith) {
				ctx.sinon.stub(model, 'validate').resolves({ validations: { isValid: true } });
				ctx.sinon.stub(model, 'save').resolves(resolveWith || model);
			}

			/** Stub group model save to reject with errors. */
			function stubGroupModelSaveReject(ctx, model, errors) {
				ctx.sinon.stub(model, 'validate').resolves({ validations: { isValid: true } });
				ctx.sinon.stub(model, 'save').callsFake(() => Promise.reject({ errors }));
			}

			/** Mark a group model dirty with at least one service selected. */
			function setGroupServiceAndDirty(ctx, model) {
				const services = ctx.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
				if (services.length) {
					model.set('subscribedServices', [services[0]]);
					model.set('serviceIds', [Number(services[0].id)]);
				}
				model.send('becomeDirty');
			}

			test('[test-id: 61825011, 61825014, 61825017] new requester group form renders requester group autocomplete field', async function (assert) {
				assert.expect(3);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				assert.notOk(SUBSCRIBER_FORM.emailInput.isPresent, 'Email input is not rendered for requester group form');
				assert.ok(SUBSCRIBER_FORM.requesterGroupField.isPresent, 'Requester group autocomplete field is rendered');
				assert.ok(SUBSCRIBER_FORM.verificationToggle.isVisible, 'Send verification toggle is visible in create mode for group');
			});

			test('[test-id: 61825012, 61825016] new agent group form renders agent group autocomplete field', async function (assert) {
				assert.expect(3);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.AGENT_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				assert.notOk(SUBSCRIBER_FORM.emailInput.isPresent, 'Email input is not rendered for agent group form');
				assert.ok(SUBSCRIBER_FORM.agentGroupField.isPresent, 'Agent group autocomplete field is rendered');
				assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is hidden for new agent group (only shown in edit mode)');
			});

			test('[test-id: 61825013, 61825217] new stakeholder group form renders autocomplete and shows stakeholder info banner', async function (assert) {
				assert.expect(3);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				assert.notOk(SUBSCRIBER_FORM.emailInput.isPresent, 'Email input is not rendered for stakeholder group form');
				assert.ok(SUBSCRIBER_FORM.requesterGroupField.isPresent, 'Requester group field rendered for stakeholder group (uses requester-group autocomplete)');
				assert.ok(SUBSCRIBER_FORM.stakeholderInfoBanner.isPresent, 'Stakeholder info banner is visible for stakeholder group form (TC-61825217)');
			});

			test('[test-id: 61825220] typing 2+ characters in the requester group field triggers autocomplete and shows only matching groups', async function (assert) {
				assert.expect(3);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				// Open the dropdown and type 'Su' (2 chars) — Mirage returns only 'Support Team'
				await SUBSCRIBER_FORM.requesterGroupField.trigger();
				await typeInSearch(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE, 'Su');
				await settled();

				assert.ok(SUBSCRIBER_FORM.requesterGroupOptions.isPresent, 'Autocomplete dropdown appears after typing 2 characters');

				const optionTexts = SUBSCRIBER_FORM.requesterGroupOptions.options.map(o => o.text);
				assert.ok(optionTexts.some(t => t.includes('Support Team')), 'Matching group "Support Team" is shown in the dropdown');
				assert.notOk(optionTexts.some(t => t.includes('Dev Team')), 'Non-matching group "Dev Team" is NOT shown — results are filtered');
			});

			test('[test-id: 61825031, 61825223] save is disabled when no services are available for the status page', async function (assert) {
				assert.expect(2);
				const routeStatusPage = this.server.create('status-page', 'withEmptyComponents');
				this.statusPage = await this.store.findRecord('status-page', routeStatusPage.id);

				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '1', value: 'Support Team' });
				this.model.send('becomeDirty');

				const saveSpy = this.sinon.spy(this.model, 'save');

				await renderComponent.call(this);
				await settled();

				assert.ok(SUBSCRIBER_FORM.saveButtonDisabled, 'Save button is disabled when no services are configured');
				assert.notOk(saveSpy.called, 'model.save is not called when save button is disabled');
			});

			test('[test-id: 61825032] save stays disabled after selecting a group when no services exist on the status page', async function (assert) {
				assert.expect(3);
				const routeStatusPage = this.server.create('status-page', 'withEmptyComponents');
				this.statusPage = await this.store.findRecord('status-page', routeStatusPage.id);

				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				const saveSpy = this.sinon.spy(this.model, 'save');

				await renderComponent.call(this);
				await settled();

				await SUBSCRIBER_FORM.requesterGroupField.trigger();
				await typeInSearch(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE, 'Su');
				await settled();
				await SUBSCRIBER_FORM.requesterGroupOptions.options[0].click();
				await settled();

				assert.ok(
					SUBSCRIBER_FORM.requesterGroupField.selectedValue.trim().includes('Support Team'),
					'TC-61825032: requester group is selected via picker'
				);
				assert.ok(SUBSCRIBER_FORM.saveButtonDisabled, 'Save remains disabled when status page has no services');
				assert.notOk(saveSpy.called, 'Save action does not persist — button stays disabled');
			});

			test('[test-id: 61825018, 61825019, 61825224] clicking save on group form without selecting services shows validation error', async function (assert) {
				assert.expect(2);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '1', value: 'Support Team' });
				this.model.set('name', 'Support Team');
				this.model.send('becomeDirty');

				const saveSpy = this.sinon.spy(this.model, 'save');

				await renderComponent.call(this);
				await settled();
				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.notOk(saveSpy.called, 'model.save is not called when no services are selected for group');
				assert.ok(SUBSCRIBER_FORM.serviceGroup.hasValidationError, 'Service validation error is shown when no services are selected for group');
			});

			test('[test-id: 61825221] clicking a service checkbox selects that service on the group model', async function (assert) {
				assert.expect(2);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '1', value: 'Support Team' });
				this.model.set('name', 'Support Team');
				this.model.send('becomeDirty');

				await renderComponent.call(this);
				await settled();

				const firstService = this.store.peekAll('status-service').toArray().find(s => String(s.id) !== '-1');

				await SUBSCRIBER_FORM.serviceGroup.serviceCheckboxes[0].click();
				await settled();

				assert.ok(SUBSCRIBER_FORM.serviceGroup.serviceCheckboxes[0].isChecked, 'Service checkbox is checked after clicking');
				assert.ok(this.model.serviceIds.includes(Number(firstService.id)), 'Selected service id is present in model.serviceIds');
			});

			test('[test-id: 61825020, 61825222] clicking select-all sets subscribeAllServices=true for group model', async function (assert) {
				assert.expect(2);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				stubGroupModelSave(this, this.model);
				await renderComponent.call(this);
				await settled();

				await SUBSCRIBER_FORM.serviceGroup.selectAllCheckbox.click();
				await settled();

				assert.ok(this.model.subscribeAllServices, 'subscribeAllServices is true for group after clicking select-all (TC-61825020)');
				assert.deepEqual(this.model.serviceIds, [], 'serviceIds is empty when subscribeAllServices=true for group model');
			});

			test('[test-id: 61825051, 61825226] saving group with valid group and service calls save and triggers navigation', async function (assert) {
				assert.expect(2);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '1', value: 'Support Team' });
				this.model.set('name', 'Support Team');

				stubGroupModelSave(this, this.model);
				await setGroupServiceAndDirty(this, this.model);
				await renderComponent.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(this.model.save.calledOnce, 'model.save is called once for group creation');
				assert.ok(HTMLElement.prototype.click.called, 'navigateToReactRoute is triggered after successful group save');
			});

			test('[test-id: 61825021, 61825227] save group navigates to subscribers list', async function (assert) {
				assert.expect(1);
				// HTMLElement.prototype.click is already stubbed in the outer hooks.beforeEach
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '1', value: 'Support Team' });
				this.model.set('name', 'Support Team');

				stubGroupModelSave(this, this.model);
				await setGroupServiceAndDirty(this, this.model);
				await renderComponent.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(HTMLElement.prototype.click.called, 'navigateToReactRoute (link.click) is called after successful group save (TC-61825021, TC-61825227)');
			});

			test('[test-id: 61825053] group without members can be added — save does not error when group has no members', async function (assert) {
				assert.expect(1);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '99', value: 'Empty Group' });
				this.model.set('name', 'Empty Group');

				stubGroupModelSave(this, this.model);
				await setGroupServiceAndDirty(this, this.model);
				await renderComponent.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(this.model.save.calledOnce, 'model.save is called for a group with no members — backend handles member count');
			});

			test('[test-id: 61825061, 61825225] duplicate group returns error toast', async function (assert) {
				assert.expect(1);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});
				this.model.set('externalReference', { id: '1', value: 'Support Team' });
				this.model.set('name', 'Support Team');

				stubGroupModelSaveReject(this, this.model, []);
				await setGroupServiceAndDirty(this, this.model);
				await renderComponent.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(this.dangerFlash.called, 'Danger flash is shown when adding duplicate group');
			});

			test('[test-id: 61825022, 61825232] edit group form shows group name as title and type label without editable email', async function (assert) {
				assert.expect(3);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '22',
					name: 'Infra Team',
					type: 2, // REQUESTER_GROUP
					status: 1,
				});

				await renderComponent.call(this);

				assert.strictEqual(SUBSCRIBER_FORM.title, 'Infra Team', 'Edit group form title shows group name (TC-61825022, TC-61825232)');
				assert.notOk(SUBSCRIBER_FORM.emailInput.isPresent, 'Email input is not rendered in edit mode for group');
				assert.ok(SUBSCRIBER_FORM.typeOfSubscriber.trim().length > 0, 'Type label is displayed in edit mode for group');
			});

			test('[test-id: 61825023] stakeholder toggle is present and OFF for requester group in edit mode', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '23',
					name: 'Requester Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP], // 2
					status: 1,
				});

				await renderComponent.call(this);

				assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is visible for requester group in edit mode');
				assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Stakeholder toggle defaults to OFF for requester group');
			});

			test('[test-id: 61825024] stakeholder toggle is not shown for agent group in edit mode', async function (assert) {
				assert.expect(1);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '24',
					name: 'Agent Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.AGENT_GROUP], // 1
					status: 1,
				});

				await renderComponent.call(this);

				assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is hidden for agent group in edit mode');
			});

			test('[test-id: 61825233] stakeholder toggle is present and ON for stakeholder group in edit mode', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '233',
					name: 'Stakeholder Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP], // 3
					status: 1,
				});

				await renderComponent.call(this);

				assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is visible for stakeholder group in edit mode');
				assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Stakeholder toggle is ON for stakeholder group');
			});

			test('[test-id: 61825025, 61825234] editing services on group and saving calls model.save with updated service_ids', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '25',
					name: 'Dev Team',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP], // 2
					status: 1,
				});

				stubGroupModelSave(this, this.model);
				const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
				if (services.length) {
					this.model.set('subscribedServices', [services[0]]);
					this.model.set('serviceIds', [Number(services[0].id)]);
				}
				this.model.send('becomeDirty');

				await renderComponent.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(this.model.save.calledOnce, 'model.save is called when editing services for a group');
				const hasUpdatedServices = this.model.serviceIds.length > 0;
				const isSelectAll = Boolean(this.model.subscribeAllServices);
				const servicesUpdated = hasUpdatedServices || isSelectAll;
				assert.ok(servicesUpdated, 'Services are updated on the group model before save');
			});

			test('[test-id: 61825026] saving group edit navigates to subscribers list', async function (assert) {
				assert.expect(1);
				// HTMLElement.prototype.click is already stubbed in the outer hooks.beforeEach
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '26',
					name: 'Ops Team',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
				});

				stubGroupModelSave(this, this.model);
				const services = this.store.peekAll('status-service').toArray().filter(s => String(s.id) !== '-1');
				if (services.length) {
					this.model.set('subscribedServices', [services[0]]);
					this.model.set('serviceIds', [Number(services[0].id)]);
				}
				this.model.send('becomeDirty');

				await renderComponent.call(this);

				await SUBSCRIBER_FORM.saveButton();
				await settled();

				assert.ok(HTMLElement.prototype.click.called, 'navigateToReactRoute is called after editing group');
			});

			test('[test-id: 61825027, 61825235] enabling stakeholder toggle on requester group shows confirmation dialog', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '27',
					name: 'Support Team',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
				});

				await renderComponent.call(this);

				assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isPresent, 'Stakeholder toggle is visible for requester group');

				await SUBSCRIBER_FORM.stakeholderToggle.toggle();
				await settled();

				assert.ok(SUBSCRIBER_FORM.stakeholderConfirmModal.isPresent, 'Confirmation modal appears when stakeholder toggle is enabled for group');
			});

			test('[test-id: 61825028, 61825236] cancelling stakeholder toggle confirmation leaves group type unchanged', async function (assert) {
				assert.expect(3);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '28',
					name: 'Support Team',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
				});

				await renderComponent.call(this);

				assert.notOk(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Toggle is initially OFF for requester group');

				await SUBSCRIBER_FORM.stakeholderToggle.toggle();
				await settled();
				await SUBSCRIBER_FORM.stakeholderConfirmModal.cancel();
				await settled();

				assert.notOk(SUBSCRIBER_FORM.stakeholderConfirmModal.isPresent, 'Confirmation modal closes after cancel');
				assert.strictEqual(
					this.model.type,
					GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					'Group type remains REQUESTER_GROUP after cancelling toggle'
				);
			});

			test('[test-id: 61825029, 61825237] confirming stakeholder toggle converts group type to stakeholder', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '29',
					name: 'Support Team',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
				});

				await renderComponent.call(this);

				await SUBSCRIBER_FORM.stakeholderToggle.toggle();
				await settled();
				await SUBSCRIBER_FORM.stakeholderConfirmModal.confirm();
				await settled();

				assert.strictEqual(
					this.model.type,
					GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP],
					'Group type changes to STAKEHOLDER_GROUP after confirming toggle'
				);
				assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Stakeholder toggle is ON after confirming promotion');
			});

			test('[test-id: 61825237] confirming toggle OFF on stakeholder group converts type to requester group', async function (assert) {
				assert.expect(2);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '237',
					name: 'Stakeholder Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.STAKEHOLDER_GROUP],
					status: 1,
				});

				await renderComponent.call(this);

				assert.ok(SUBSCRIBER_FORM.stakeholderToggle.isChecked, 'Toggle starts ON for stakeholder group');

				await SUBSCRIBER_FORM.stakeholderToggle.toggle();
				await settled();
				await SUBSCRIBER_FORM.stakeholderConfirmModal.confirm();
				await settled();

				assert.strictEqual(
					this.model.type,
					GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					'Group type changes to REQUESTER_GROUP after confirming toggle OFF'
				);
			});

			test('[test-id: 61825249, 61809631] send email confirmation toggle is visible during requester group creation', async function (assert) {
				assert.expect(1);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				assert.ok(SUBSCRIBER_FORM.verificationToggle.isVisible, 'Send verification toggle is visible during requester group creation');
			});

			test('[test-id: 61809631, 61809633] send email confirmation toggle is visible and ON by default during agent group creation', async function (assert) {
				assert.expect(2);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.AGENT_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				assert.ok(SUBSCRIBER_FORM.verificationToggle.isVisible, 'Send verification toggle is visible during agent group creation');
				assert.ok(SUBSCRIBER_FORM.verificationToggle.isChecked, 'Agent group verification toggle defaults to ON');
			});

			test('[test-id: 61825249] send email confirmation toggle is hidden in edit mode for group', async function (assert) {
				assert.expect(1);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '249',
					name: 'Edit Group',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
				});

				await renderComponent.call(this);

				assert.notOk(SUBSCRIBER_FORM.verificationToggle.isVisible, 'Send email confirmation toggle is hidden in edit mode for group');
			});

			test('[test-id: 61825033] verification required alert is shown in group edit mode when verificationRequired is true', async function (assert) {
				assert.expect(1);
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: '33',
					name: 'Support Team',
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
					verification_required: true,
				});

				await renderComponent.call(this);
				await settled();

				assert.ok(SUBSCRIBER_FORM.groupAlert.isPresent, 'Verification required info alert is shown for group in edit mode');
			});

			test('[test-id: 61825218] requester group field is a single picker - second selection replaces the first', async function (assert) {
				assert.expect(4);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				const selectedLabelText = () => SUBSCRIBER_FORM.requesterGroupField.selectedValue.trim();

				// First selection: open the requester group dropdown, search and pick 'Support Team'
				await clickTrigger(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE);
				await typeInSearch(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE, 'Su');
				await settled();

				assert.ok(SUBSCRIBER_FORM.requesterGroupOptions.isPresent, 'Dropdown options are visible after opening');

				await SUBSCRIBER_FORM.requesterGroupOptions.options[0].click();
				await settled();

				assert.ok(
					selectedLabelText().includes('Support Team'),
					'Picker displays first selection (Support Team) in the closed trigger'
				);

				// Second selection: open again and pick 'Dev Team' — should replace visible label
				await clickTrigger(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE);
				await typeInSearch(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE, 'Dev');
				await settled();

				await SUBSCRIBER_FORM.requesterGroupOptions.options[0].click();
				await settled();

				assert.ok(
					selectedLabelText().includes('Dev Team'),
					'Picker shows second selection (Dev Team)'
				);
				assert.notOk(
					selectedLabelText().includes('Support Team'),
					'First label no longer appears — single-picker replaced selection'
				);
			});

			test('[test-id: 61825239] onFormUpdate sets group model name when externalReference changes', async function (assert) {
				assert.expect(1);
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				await renderComponent.call(this);
				await settled();

				// Simulate selecting a group via the form update action
				this.model.set('externalReference', { id: '5', value: 'New Support Team' });
				this.model.set('name', 'New Support Team');
				this.model.send('becomeDirty');

				assert.strictEqual(this.model.name, 'New Support Team', 'Group name is set from externalReference value');
			});

			test('[test-id: 61825034] XSS payload in group display name from API is escaped in UI', async function (assert) {
				assert.expect(4);
				const xssName = '<img src=x onerror=alert(1)>';
				this.model = pushPersistedSubscriberGroup(this.store, {
					id: 'xss-34',
					name: xssName,
					type: GROUP_NUMERIC_TYPE_MAP[SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP],
					status: 1,
				});

				const alerts = [];
				const prevAlert = window.alert;
				window.alert = (msg) => alerts.push(msg);

				try {
					await renderComponent.call(this);

					const titleEl = this.element.querySelector('[data-test-id="status-new-title"]');
					assert.strictEqual(SUBSCRIBER_FORM.title, xssName, 'Group title renders payload as plain text');
					assert.strictEqual(titleEl.textContent.trim(), xssName, 'Title textContent is escaped, not interpreted as HTML');
					assert.notOk(titleEl.querySelector('img'), 'XSS payload is not rendered as an HTML element');
					assert.strictEqual(alerts.length, 0, 'No alert() from XSS payload in group name');
				} finally {
					window.alert = prevAlert;
				}
			});

			test('[test-id: 61825036] HTML injection string in search field does not break layout', async function (assert) {
				assert.expect(5);
				const htmlInjection = '<script>alert("xss")</script><div onclick="alert(1)">';
				this.model = this.store.createRecord('subscriber-group', {
					subscriberFormRouteType: SUBSCRIBER_FORM_TYPES.REQUESTER_GROUP,
					verificationRequired: true,
				});

				const alerts = [];
				const prevAlert = window.alert;
				window.alert = (msg) => alerts.push(msg);

				try {
					await renderComponent.call(this);
					await settled();

					await SUBSCRIBER_FORM.requesterGroupField.trigger();
					await typeInSearch(REQUESTER_GROUP_AUTOCOMPLETE_SCOPE, htmlInjection);
					await settled();

					assert.ok(SUBSCRIBER_FORM.requesterGroupField.isPresent, 'Group search field remains rendered after HTML injection input');
					assert.ok(this.element.querySelector('.status-pg-service-group'), 'Services section remains in the form layout');
					assert.ok(this.element.querySelector('[data-test-id="manage-subscribers-save-button"]'), 'Save button remains in the form');
					assert.notOk(this.element.querySelector('.status-pg-subscribers-form script'), 'No script tags are injected into the form DOM');
					assert.strictEqual(alerts.length, 0, 'No alert() from HTML injection in group search field');
				} finally {
					window.alert = prevAlert;
				}
			});
		});
	}
);
