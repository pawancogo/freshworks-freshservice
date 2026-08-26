import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled, click, triggerEvent } from '@ember/test-helpers';
import { set, setProperties } from "@ember/object";
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import manageIntegration from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit-monitoring-tool';
import advancedSettingsModal from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit-monitoring-tool/advanced-settings';
import headerActionButtons from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit-monitoring-tool/header-actions';
import editEmailPayloadModal from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit-monitoring-tool/edit-payload/email';
import editWebhookPayloadModal from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit-monitoring-tool/edit-payload/webhook';
import payloadInput from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/payload-input';
import unsavedChangesWarning from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/unsaved-changes-warning';
import VIEW_INTEGRATION from 'freshservice/tests/pages/components/admin/itom/alert-integrations/show';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { PAYLOAD_CONFIG_STATUS, PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';
import headerActions from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit/header-actions';
import { run } from '@ember/runloop';
import { jsonStringify } from 'freshservice/utils/common';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci', 'delete_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management'],
	temp_features: ['itom_alert_custom_fields', 'itom_alert_log_payload'],
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	isCurrentWsIncidentEnabled: () => true
};

const EMAIL_PAYLOAD = {
	from: 'sender@example.com',
	subject: 'Test Email',
	body_text: 'A quick brown fox jumps over the lazy dog'
};

async function renderComponent(record) {
	const integration = await this.store.findRecord('integration', record.id);
	this.setProperties({
		model: integration,
		navigateToServiceDetails: this.stub
	});
	await this.integrationService.getIntegrationAndSourceById.perform(record.id);

	await render(hbs`
		<LinkTo data-testid="internal-link" @route="admin.itom.alert-rules.new">{{t "test"}}</LinkTo>
		<Admin::Itom::AlertIntegrations::Integrations::EditMonitoringTool @model={{this.model}} />`
	);
}

async function mountReactComponent() {
	this.channel = new MessageChannel();
	const selectorId = REACT_COMPONENTS_MAP.alert.alertPayloadMapping.selectorId;

	const event = new MessageEvent('message', {
		data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${selectorId}` },
		ports: [this.channel.port2]
	});

	await window.dispatchEvent(event);

	await this.channel.port1.postMessage({
		action: 'componentMounted',
		payload: { message: 'Component Mounted', domElementSelectorId: `#${selectorId}` },
	});

	await settled();
	return this.channel;
}

module("Integration | Component | admin/itom/alert-integrations/integrations/edit-monitoring-tool", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup("service:store");

		this.integrationService = this.owner.lookup('service:alert-integration');
		this.server.loadFixtures('sources');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);
		this.stub = sinon.stub();

		this.evalStub = sinon.stub(window, 'eval');
		this.reactRefreshStub = {
			default: {
				injectIntoGlobalHook: this.stub
			}
		};

		const getComponentMock = () => {
			return {
				default: (args) => {
					this.notify = args.props.notify;
				}
			};
		};

		this.remoteEntryStub = {
			get: sinon.stub().callsFake((path) => {
				if (path === './renderComponent') {
					return Promise.resolve(getComponentMock);
				}
				return Promise.resolve({});
			}),
			init: sinon.stub().resolves()
		};

		this.evalStub.callsFake((args) => {
			if (args.includes('remoteEntry')) {
					return Promise.resolve(this.remoteEntryStub);
			} else if (args.includes('@react-refresh')) {
					return Promise.resolve(this.reactRefreshStub);
			}
		});

		this.payloadAwaiterRts = this.owner.lookup('service:sockets.alert-integration.payload-awaiter-rts');
		this.integrationDetailsRts = this.owner.lookup('service:sockets.alert-integration.integration-details-rts');
		setProperties(this.integrationDetailsRts, {
			_socketActionsRts: { isConnected: true, isInited: true },
			initializeRTSConnection: this.stub,
			closeRTSConnection: this.stub
		});
		setProperties(this.payloadAwaiterRts, {
			isSubscribed: true,
			socketActionsRts: { isInited: true },
			subscribePayloadAwaiterChannel: this.stub,
			unSubscribePayloadAwaiterChannel: this.stub
		});

		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.currentRoute = {
			queryParams: {}
		};
		this.router.setupRouter();
	});

	hooks.afterEach(function () {
		this.evalStub.restore();
	});

	test("should render default manage integrations page", async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Email', source_id: 20, step: 1 });
		await renderComponent.call(this, record);

		assert.equal(VIEW_INTEGRATION.pageTitle, this.model.name, "Default Integration with name is rendered successfully");
		assert.equal(VIEW_INTEGRATION.integrationDesc, this.model.description, "Default Integration with description is rendered successfully");
	});


	test('should render manage integrations page with webhook integration', async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, step: 1 });
		const successFlashSpy = spyFlashMessage('success');

		await renderComponent.call(this, record);
		await payloadInput.mode.manual.click();
		await payloadInput.textarea.fillIn('{"key": "value"}');
		await manageIntegration.footer.next.click();

		assert.ok(await successFlashSpy.calledWith(this.intl.t('fs.ams.admin.alert_integration.status_texts.update_success')), 'Success message displayed');
	});

	test('should close rts on beforeunload event', async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, step: 1 });

		await renderComponent.call(this, record);

		const event = new Event('beforeunload');
		window.dispatchEvent(event);

		assert.ok(this.integrationDetailsRts.closeRTSConnection.calledWith(true), 'closeRTSConnection called');
	});

	test('should render manage integrations page with email integration waiting already', async function (assert) {
		const record = this.server.create('integration', { step: 1, payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withEmail');

		await renderComponent.call(this, record);

		await manageIntegration.emailToggle.click();
		assert.ok(payloadInput.isHidden, 'Payload input is hidden');
		await manageIntegration.emailToggle.click();
		assert.ok(payloadInput.isVisible, 'Payload input is visible');
	});

	test('should save email integration with manual payload', async function (assert) {
		const record = this.server.create('integration', { step: 1, payload_configuration_state: PAYLOAD_CONFIG_STATUS.RECEIVED }, 'withEmail', 'withEmailPayload');

		await renderComponent.call(this, record);
		await payloadInput.mode.manual.click();
		await payloadInput.from.fillIn(EMAIL_PAYLOAD.from);
		await payloadInput.subject.fillIn(EMAIL_PAYLOAD.subject);
		await payloadInput.textarea.fillIn(EMAIL_PAYLOAD.body_text);
		await manageIntegration.footer.next.click();
		await settled();
		assert.equal(manageIntegration.emailPreview.from.text, EMAIL_PAYLOAD.from, 'From email is shown in preview');
		assert.equal(manageIntegration.emailPreview.subject.text, EMAIL_PAYLOAD.subject, 'Subject is shown in preview');
		assert.equal(manageIntegration.emailPreview.bodyText.text, EMAIL_PAYLOAD.body_text, 'body text is shown in preview');
	});

	test('should save email integration with empty payload', async function (assert) {
		this.server.emptyPayload = true;
		const record = this.server.create('integration', { step: 1, payload_configuration_state: PAYLOAD_CONFIG_STATUS.RECEIVED }, 'withEmail');
		await renderComponent.call(this, record);
		await payloadInput.mode.manual.click();
		await payloadInput.from.fillIn(EMAIL_PAYLOAD.from);
		await payloadInput.subject.fillIn(EMAIL_PAYLOAD.subject);
		await payloadInput.textarea.fillIn(EMAIL_PAYLOAD.body_text);

		await manageIntegration.emailToggle.click();

		await manageIntegration.footer.save.click();

		const integration = this.store.peekRecord('integration', record.id);
		assert.deepEqual(integration.payload, {}, 'Payload is empty');
	});

	test('should move to mapping screen on successful save', async function (assert) {
		const record = this.server.create('integration', { step: 1, payload_configuration_state: PAYLOAD_CONFIG_STATUS.RECEIVED }, 'withEmail', 'withEmailPayload');
		await renderComponent.call(this, record);
		await manageIntegration.footer.next.click();
		assert.ok(manageIntegration.customPayloadMapping.isPresent, 'Custom payload mapping is rendered');
	});

	test('should render manage integrations page with payload mapping shimmer', async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED });
		await renderComponent.call(this, record);
		await settled();
		assert.ok(manageIntegration.customPayloadMapping.shimmer.isPresent, 'Payload mapping shimmer is present');
	});

	test('should enable save button on receipt of dirty status', async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		assert.ok(manageIntegration.footer.save.isDisabled, 'Save button is disabled initially');
		if (this.notify) {
			this.notify({
				type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY,
				value: {
					isDirty: true
				}
			})
		}
		await settled();
		assert.notOk(manageIntegration.customPayloadMapping.shimmer.isPresent, 'Payload mapping shimmer is hidden');
		assert.notOk(manageIntegration.footer.save.isDisabled, 'Save button is enabled after field dirty status');
	});

	test('should enable save button on receipt of dirty status for email integration', async function (assert) {
		const record = this.server.create('integration', { payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2 }, 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record, true);
		await mountReactComponent.call(this);
		assert.ok(manageIntegration.footer.save.isDisabled, 'Save button is disabled initially');
		if (this.notify) {
			this.notify({
				type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY,
				value: {
					isDirty: true
				}
			})
		}
		await settled();
		assert.notOk(manageIntegration.footer.save.isDisabled, 'Save button is enabled after field dirty status');
	});

	test('should notify about advanced settings update', async function (assert) {
		sinon.stub(run, 'later').callsFake((callback) => {
			callback();
		});
		const record = this.server.create('integration', {
			sourceName: 'Email', source_id: 20, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2
		}, 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record, true);
		await mountReactComponent.call(this);
		await settled();
		await headerActions.clickAdvanceSettingsBtn();
		await advancedSettingsModal.reopenInterval.fillIn('20');
		await advancedSettingsModal.save.click();
		await settled();
		assert.notOk(headerActions.isAdvanceSettingsModalOpened, 'Advanced settings modal is closed');
	});

	test('should save integration details with provided data', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		const payload = {
			payloadMappings: { subject: { fields: [{ id: '1', source: 'subject', regex: '(.*)', template: '{{matchgroup1}}' }], main_template: '{{1}}' } },
			severityMappings: { ok: ['ok'], warning: ['warn'], critical: ['crit'], error: ['err'] },
			alertAggregationFields: ['subject'],
			isValid: true,
		};
		const successFlashSpy = spyFlashMessage('success');
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		if (this.notify) {
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY, value: { isDirty: true } });
			await settled();
			await manageIntegration.footer.save.click();
			await settled();
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS, value: payload });
			await settled();
		}
		const newRecord = this.store.peekRecord('integration', record.id);
		const newSeverityMappings = newRecord.severityMappings.toJSON();
		assert.deepEqual(newRecord.customPayloadMappings, payload.payloadMappings, 'Payload mappings are set');

		assert.deepEqual(newSeverityMappings.ok, payload.severityMappings.ok, 'ok severity mappings are set');
		assert.deepEqual(newSeverityMappings.warning, payload.severityMappings.warning, 'warning severity mappings are set');
		assert.deepEqual(newSeverityMappings.critical, payload.severityMappings.critical, 'critical severity mappings are set');
		assert.deepEqual(newSeverityMappings.error, payload.severityMappings.error, 'error severity mappings are set');

		assert.deepEqual(newRecord.alertAggregationFields, payload.alertAggregationFields, 'Alert aggregation fields');
		assert.ok(await successFlashSpy.calledWith(this.intl.t('fs.ams.admin.alert_integration.status_texts.update_success')), 'Success message displayed');
		assert.ok(this.router.transitionTo.calledWith(EMBER_ROUTES.alert_integration.index.name), 'Navigate to integration list called once');
	});

	test('should save integration details with provided data and redirect to service details', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		this.sinon.stub(this.router.currentRoute, 'queryParams').get(() => {
			return {
				service_id: 1
			};
		});

		const payload = {
			payloadMappings: { subject: { fields: [{ id: '1', source: 'subject', regex: '(.*)', template: '{{matchgroup1}}' }], main_template: '{{1}}' } },
			severityMappings: { ok: ['ok'], warning: ['warn'], critical: ['crit'], error: ['err'] },
			alertAggregationFields: ['subject'],
			isValid: true,
		};
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		if (this.notify) {
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY, value: { isDirty: true } });
			await settled();
			await manageIntegration.footer.save.click();
			await settled();
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS, value: payload });
			await settled();
		}
		assert.ok(this.router.transitionTo.calledWith(EMBER_ROUTES.services.show.alert_configurations.name, 1), 'Navigate to service details called once');
	});

	test('should fail save integration details with provided data', async function (assert) {
		this.server.apiFailed = true;
		const dangerFlashSpy = spyFlashMessage('danger');
		const payload = {
			payloadMappings: { subject: { fields: [{ id: '1', source: 'subject', regex: '(.*)', template: '{{matchgroup1}}' }], main_template: '{{1}}' } },
			severityMappings: { ok: ['ok'], warning: ['warn'], critical: ['crit'], error: ['err'] },
			alertAggregationFields: ['subject'],
			isValid: true,
		};
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		if (this.notify) {
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY, value: { isDirty: true } });
			await settled();
			await manageIntegration.footer.save.click();
			await settled();
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS, value: payload });
			await settled();
		}

		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			'Failure toast message is displayed as expected'
		);
	});

	test('should fail save integration details with same name error', async function (assert) {
		this.server.sameNameError = true;
		const dangerFlashSpy = spyFlashMessage('danger');
		const payload = {
			payloadMappings: { subject: { fields: [{ id: '1', source: 'subject', regex: '(.*)', template: '{{matchgroup1}}' }], main_template: '{{1}}' } },
			severityMappings: { ok: ['ok'], warning: ['warn'], critical: ['crit'], error: ['err'] },
			alertAggregationFields: ['subject'],
			isValid: true,
		};
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, step: 2 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		if (this.notify) {
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY, value: { isDirty: true } });
			await settled();
			await manageIntegration.footer.save.click();
			await settled();
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS, value: payload });
			await settled();
		}

		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.ams.admin.alert_integration.status_texts.name_already_taken', { integration_name: record.name })),
			'Failure toast message is displayed as expected'
		);
	});


	test('should edit payload from payload preview', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, payload: { hello: 'world' } });
		await renderComponent.call(this, record);
		assert.ok(manageIntegration.payloadPreview.preview.isPresent, 'Payload preview is present');
		assert.equal(manageIntegration.payloadPreview.preview.text, "{ \"hello\": \"world\" }", 'Payload preview content matches the record payload');
	});

	test('should update advanced settings', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		const record = this.server.create('integration', 'withEmail');
		await renderComponent.call(this, record);
		setProperties(this.model, { payload: { ...EMAIL_PAYLOAD, subject: 'Modified' }});
		await manageIntegration.advancedSettingsCta.click();
		await advancedSettingsModal.reopenInterval.fillIn('10');
		await advancedSettingsModal.aggregationInterval.fillIn('5');
		await advancedSettingsModal.resetAcknowledgeOn.click();
		await advancedSettingsModal.save.click();
		assert.equal(record.advanced_settings.reopen_interval, 10);
		assert.equal(record.advanced_settings.aggregation_interval, 5);
		assert.true(record.advanced_settings.reset_acknowledge_by, 'Reset acknowledge on reopen is set');
	});

	test('should update advanced settings in webhook mapping page after editing payload', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		const record = this.server.create('integration', { step: 2, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, source_id: 5 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		await manageIntegration.payloadPreview.editPayload.click();
		await editWebhookPayloadModal.payload.fillIn(jsonStringify({"payload": 1234, "array": [{ "key": "value" }], "obj": { "key": "value" }, "numberedKey1": { "key1": "value1" } }));
		await editWebhookPayloadModal.update.click();
		await editWebhookPayloadModal.editConfirmation.submit.click();

		await manageIntegration.advancedSettingsCta.click();
		await advancedSettingsModal.reopenInterval.fillIn('20');
		await advancedSettingsModal.aggregationInterval.fillIn('5');
		await advancedSettingsModal.resetAcknowledgeOn.click();
		await advancedSettingsModal.save.click();
		assert.equal(record.advanced_settings.reopen_interval, 20);
		assert.equal(record.advanced_settings.aggregation_interval, 5);
		assert.true(record.advanced_settings.reset_acknowledge_by, 'Reset acknowledge on reopen is set');
	});

	test('should update advanced settings for webhook', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		const record = this.server.create('integration', { step: 2, payload_configuration_state: 3 }, 'withWebhook');
		await renderComponent.call(this, record);
		await manageIntegration.advancedSettingsCta.click();
		await advancedSettingsModal.reopenInterval.fillIn('10');
		await advancedSettingsModal.aggregationInterval.fillIn('5');
		await advancedSettingsModal.resetAcknowledgeOn.click();
		await advancedSettingsModal.storePayload.click();
		await advancedSettingsModal.save.click();
		assert.equal(record.advanced_settings.reopen_interval, 10);
		assert.equal(record.advanced_settings.aggregation_interval, 5);
		assert.true(record.advanced_settings.reset_acknowledge_by, 'Reset acknowledge on reopen is set');
		assert.true(record.advanced_settings.store_raw_payload, 'Store raw payload is set');
	});

	test('should fail update advanced settings', async function (assert) {
		this.server.apiFailed = true;
		const dangerFlashSpy = spyFlashMessage('danger');
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		const record = this.server.create('integration', 'withEmail');
		const reopenInterval = record.advanced_settings.reopen_interval;
		await renderComponent.call(this, record);
		await manageIntegration.advancedSettingsCta.click();
		await advancedSettingsModal.reopenInterval.fillIn('10');
		await advancedSettingsModal.resetAcknowledgeOn.click();
		await advancedSettingsModal.save.click();
		assert.equal(record.advanced_settings.reopen_interval, reopenInterval, 'Advanced settings are not updated on API failure');
		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
			'Failure toast message is displayed as expected'
		);
	});

	test('should update email payload', async function (assert) {
		const record = this.server.create('integration', { step: 2, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED }, 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		await manageIntegration.editEmailPayloadCta.click();
		await editEmailPayloadModal.from.fillIn(EMAIL_PAYLOAD.from);
		await editEmailPayloadModal.cancel.click();
		assert.notEqual(record.payload.from, EMAIL_PAYLOAD.from, 'Email payload is not updated on cancel');
		await manageIntegration.editEmailPayloadCta.click();
		await editEmailPayloadModal.from.fillIn(EMAIL_PAYLOAD.from);
		await editEmailPayloadModal.save.click();
		assert.ok(editEmailPayloadModal.isHidden, 'Edit email payload modal is closed on save');
	});

	test('should show waiting state on email payload', async function (assert) {
		const record = this.server.create('integration', { step: 2, payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withEmail', 'withEmailPayload');
		await renderComponent.call(this, record);
		await manageIntegration.editEmailPayloadCta.click();
		assert.ok(payloadInput.dataAwaiter.isPresent, 'Data status awaiter is present');
		await editEmailPayloadModal.cancel.click();

		// change status to received
		set(this.model, 'pendingPayload', EMAIL_PAYLOAD);
		set(this.model, 'payloadConfigurationState', PAYLOAD_CONFIG_STATUS.RECEIVED);
		await this.model.save();
		await manageIntegration.editEmailPayloadCta.click();
		await settled();
		assert.ok(editEmailPayloadModal.from.isPresent, 'Email payload form is present');
	});

	test('should show waiting state on webhook payload', async function (assert) {
		const record = this.server.create('integration', { step: 2, payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withWebhook');
		await renderComponent.call(this, record);
		await manageIntegration.payloadPreview.editPayload.click();
		assert.ok(payloadInput.dataAwaiter.isPresent, 'Data status awaiter is present');
	});

	test('should change to received from waiting after receiving', async function (assert) {
		const record = this.server.create('integration', { step: 2, payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withEmail', 'withEmailPayload');
		await renderComponent.call(this, record);
		// changing status to received
		this.server.payloadConfigState = PAYLOAD_CONFIG_STATUS.RECEIVED;
		await manageIntegration.editEmailPayloadCta.click();
		assert.notOk(payloadInput.dataAwaiter.isPresent, 'Data status awaiter is present');
	});
	
	test('should change to received from waiting after receiving in webhook', async function (assert) {
		const record = this.server.create('integration', { step: 2, payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withWebhook');
		await renderComponent.call(this, record);
		// changing status to received
		this.server.payloadConfigState = PAYLOAD_CONFIG_STATUS.RECEIVED;
		await manageIntegration.payloadPreview.editPayload.click();
		assert.notOk(payloadInput.dataAwaiter.isPresent, 'Data status awaiter is present');
	});

	test('should delete integration', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		const record = this.server.create('integration', 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record);
		await manageIntegration.headerActions.menu.click();
		await manageIntegration.headerActions.dropdown.delete.click();
		await headerActionButtons.delete.click();
		assert.ok(this.router.transitionTo.calledWith(EMBER_ROUTES.alert_integration.index.name), 'Navigate to integration list called');
	});

	test('should fail delete integration', async function (assert) {
		this.server.abortDeleteWithoutError = true;
		const dangerFlashSpy = spyFlashMessage('danger');
		const record = this.server.create('integration', 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record);
		await manageIntegration.headerActions.menu.click();
		await manageIntegration.headerActions.dropdown.delete.click();
		await headerActionButtons.delete.click();
		assert.ok(
			dangerFlashSpy.calledWithExactly(this.intl.t('fs.ams.admin.integration.delete_failure')),
			'Failure toast message is displayed as expected'
		);
	});

	test('should edit webhook payload', async function (assert) {
		const record = this.server.create('integration', { step: 2, source_id: 5, payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED, payload: '{"hello": "world"}' });
		const validPayload = jsonStringify({"payload": 1234, "array": [{ "key": "value" }], "obj": { "key": "value" }, "numberedKey1": { "key1": "value1" } });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);
		await manageIntegration.payloadPreview.editPayload.click();
		await editWebhookPayloadModal.payload.fillIn('[]');
		await editWebhookPayloadModal.update.click();
		assert.equal(editWebhookPayloadModal.payloadError.text, this.intl.t('fs.ams.admin.integration.validation.array_not_allowed'), 'Payload validation error is shown for array type json');
		await editWebhookPayloadModal.payload.fillIn('invalid json');
		assert.equal(editWebhookPayloadModal.payloadError.text, this.intl.t('fs.validation.invalid_json'), 'Payload validation error is shown for invalid json');
		await editWebhookPayloadModal.payload.fillIn('{}');
		assert.equal(editWebhookPayloadModal.payloadError.text, this.intl.t('fs.validation.invalid_json'), 'Payload validation error is shown for invalid json');
		await editWebhookPayloadModal.payload.fillIn(validPayload);
		assert.notEqual(editWebhookPayloadModal.payloadError.text, this.intl.t('fs.validation.invalid_json'), 'Payload validation error is shown for invalid json');
		assert.notEqual(editWebhookPayloadModal.payloadError.text, this.intl.t('fs.ams.admin.integration.validation.array_not_allowed'), 'Payload validation error is shown for array type json');
		await editWebhookPayloadModal.update.click();
		assert.equal(this.model.webhookSamplePayload, validPayload, 'payload is equal as set');

		// discard changes
		await manageIntegration.payloadPreview.editPayload.click();
		await editWebhookPayloadModal.payload.fillIn('{"hello": "world123"}');
		await editWebhookPayloadModal.cancel.click();
		assert.equal(this.model.webhookSamplePayload, validPayload, 'payload is same as previous payload');

		// save with only payload value changes
		await manageIntegration.payloadPreview.editPayload.click();
		await editWebhookPayloadModal.payload.fillIn('{"payload": "sample"}');
		await editWebhookPayloadModal.update.click();
		await editWebhookPayloadModal.editConfirmation.submit.click();
		await manageIntegration.footer.save.click();
		assert.equal(this.model.webhookSamplePayload, '{"payload": "sample"}', 'payload is updated as expected');
	});

	test('should show unsaved changes warning', async function (assert) {
		this.router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		const record = this.server.create('integration', { name: 'Integration 1', source_id: 5 }, 'withWebhook');
		await renderComponent.call(this, record);
		await manageIntegration.name.fillIn('Integration 2');
		await click('[data-testid="internal-link"]');
		assert.ok(unsavedChangesWarning.isPresent, 'Unsaved changes warning appeared');
		await unsavedChangesWarning.footer.back.click();
		await triggerEvent(window, 'beforeunload');
		assert.notOk(unsavedChangesWarning.isPresent, 'Unsaved changes warning disappeared');

		await click('[data-testid="internal-link"]');
		await unsavedChangesWarning.footer.exit.click();
		assert.ok(this.router.transitionTo.calledWith('admin.itom.alert-rules.new'), 'Router transitioned to integrations');
	});

	test('should not show unsaved changes warning when there is no dirty attributes', async function (assert) {
		const record = this.server.create('integration', { name: 'Integration 1', source_id: 5 }, 'withWebhook');
		await renderComponent.call(this, record);
		await click('[data-testid="internal-link"]');

		assert.ok(this.integrationDetailsRts.closeRTSConnection.calledWith(true), 'closeRTSConnection called');
	});
});
