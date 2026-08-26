import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render, settled, waitFor } from '@ember/test-helpers';
import { setProperties } from "@ember/object";
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import manageIntegration from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations';
import emailMapping from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/email-mapping';
import payloadInput from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/payload-input';
import VIEW_INTEGRATION from 'freshservice/tests/pages/components/admin/itom/alert-integrations/show';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import { PAYLOAD_MAPPING_NOTIFICATION, PAYLOAD_CONFIG_STATUS } from 'freshservice/constants/ams/integration';
import headerActions from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit/header-actions';
import { run } from '@ember/runloop';

const TEST_USER = {
	privileges: ['manage_ci', 'view_alerts', 'manage_alerts', 'configure_alert_management'],
	preferences: { shortcuts_enabled: false },
	scoped_privileges: { 0: ['manage_ci', 'delete_ci'], 1: [], 2: [], 3: [] }
};

const TEST_ACCOUNT = {
	features: ['service_awareness', 'alert_management'],
	temp_features: [],
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

const EMAIL_PAYLOAD = {
	from: 'sender@example.com',
	subject: 'Test Email',
	body_text: 'A quick brown fox jumps over the lazy dog'
};

async function renderComponent(record, isEmailMapping = false) {
	const integration = await this.store.findRecord('integration', record.id);
	this.setProperties({
		model: integration,
		navigateToAdvancedSettings: this.stub,
		navigateToIntegrationsList: this.stub,
		navigateToServiceDetails: this.stub
	});

	const contentWrapper = isEmailMapping ? '.itom-ams-mon-tool .ams-mon-tools-show' : '.alerts_admin_itom_alert_integration_show .content-wrapper';

	await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::ManageIntegrations @model={{this.model}} @navigateToAdvancedSettings={{this.navigateToAdvancedSettings}} @navigateToIntegrationsList={{this.navigateToIntegrationsList}} @navigateToServiceDetails={{this.navigateToServiceDetails}}></Admin::Itom::AlertIntegrations::Integrations::ManageIntegrations>`);
	await waitFor(contentWrapper, { timeout: 2000 });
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

module("Integration | Component | admin | itom | alert-integrations | manage-integrations", function (hooks) {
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

		this.integrationDetailsRts = this.owner.lookup('service:sockets.alert-integration.integration-details-rts');
		setProperties(this.integrationDetailsRts, {
			_socketActionsRts: { isConnected: true, isInited: true },
			initializeRTSConnection: this.stub,
			closeRTSConnection: this.stub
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
		const record = this.server.create('integration', { sourceName: 'Email', source_id: 20 });
		await renderComponent.call(this, record);

		assert.equal(VIEW_INTEGRATION.pageTitle, this.model.name, "Default Integration with name is rendered successfully");
		assert.equal(VIEW_INTEGRATION.integrationDesc, this.model.description, "Default Integration with description is rendered successfully");
	});

	test('should close rts on beforeunload event', async function (assert) {
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5 });

		await renderComponent.call(this, record);

		const event = new Event('beforeunload');
		window.dispatchEvent(event);

		assert.ok(this.integrationDetailsRts.closeRTSConnection.calledWith(true), 'closeRTSConnection called');
	});

	test('should render manage integrations page with email integration', async function (assert) {
		const record = this.server.create('integration', { payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withEmail');

		await renderComponent.call(this, record);

		await manageIntegration.emailToggle.click();
		assert.ok(payloadInput.isHidden, 'Payload input is hidden');
		await manageIntegration.emailToggle.click();
		assert.ok(payloadInput.isVisible, 'Payload input is visible');
	});

	test('should save email integration with empty payload', async function (assert) {
		this.server.emptyPayload = true;
		const record = this.server.create('integration', { payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING }, 'withEmail');
		await renderComponent.call(this, record);
		await payloadInput.mode.manual.click();
		await payloadInput.from.fillIn(EMAIL_PAYLOAD.from);
		await payloadInput.subject.fillIn(EMAIL_PAYLOAD.subject);
		await payloadInput.textarea.fillIn(EMAIL_PAYLOAD.body_text);

		await manageIntegration.emailToggle.click();

		await manageIntegration.footer.next.click();

		const integration = this.store.peekRecord('integration', record.id);
		assert.deepEqual(integration.payload, {}, 'Payload is empty');
	});

	test('should show validation error on empty aggregation field', async function (assert) {
		const record = this.server.create('integration', { alert_aggregation_fields: [], payload_configuration_state: PAYLOAD_CONFIG_STATUS.RECEIVED }, 'withEmail');
		await renderComponent.call(this, record);
		await manageIntegration.emailToggle.click();
		await manageIntegration.footer.next.click();
		assert.equal(manageIntegration.alertAggregation.error, this.intl.t('fs.validation.value_required'));
	});

	test('should show validation error on exceeding limit of alert aggregation field', async function (assert) {
		const record = this.server.create('integration', { alert_aggregation_fields: ['test', 'test1', 'test2'] }, 'withEmail');
		await renderComponent.call(this, record);
		await manageIntegration.footer.next.click();

		assert.equal(manageIntegration.alertAggregation.error, this.intl.t('fs.ams.admin.mtool.aggregation.hint'));
	});

	test('should move to mapping screen on successful save', async function (assert) {
		const record = this.server.create('integration', { payload_configuration_state: PAYLOAD_CONFIG_STATUS.RECEIVED }, 'withEmail');
		await renderComponent.call(this, record);
		await manageIntegration.emailToggle.click();
		await manageIntegration.footer.next.click();
		assert.dom(manageIntegration.footer.save.scope).hasClass('disabled', 'Save button should be disabled');
	});

	test('should render manage integrations page with payload mapping shimmer', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
		await renderComponent.call(this, record);
    await settled();
		assert.ok(manageIntegration.customPayloadMapping.shimmer.isPresent, 'Payload mapping shimmer is present');
	});

	test('should enable save button on receipt of dirty status', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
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
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', {
			sourceName: 'Email', source_id: 20, payload_configuration_state: 3,
		}, 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record, true);
		await mountReactComponent.call(this);
		assert.ok(emailMapping.footer.save.isDisabled, 'Save button is disabled initially');
		if (this.notify) {
			this.notify({
				type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY,
				value: {
					isDirty: true
				}
			})
		}
		await settled();
		assert.notOk(emailMapping.footer.save.isDisabled, 'Save button is enabled after field dirty status');
	});

	test('should notify about advanced settings update', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		sinon.stub(run, 'later').callsFake((callback) => {
      callback();
    });
		const record = this.server.create('integration', {
			sourceName: 'Email', source_id: 20, payload_configuration_state: 3,
		}, 'withEmailPayload', 'withEmail');
		await renderComponent.call(this, record, true);
		await mountReactComponent.call(this);
		await settled();
		await headerActions.clickAdvanceSettingsBtn();
		await headerActions.changeReopenInterval('20');
		await headerActions.saveAdvancedSettingBtn();
		await settled();
		assert.notOk(headerActions.isAdvanceSettingsModalOpened, 'Advanced settings modal is closed');
	});

	test('should open advanced settings', async function (assert) {
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
		await renderComponent.call(this, record);
		await mountReactComponent.call(this);

		if (this.notify) {
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY, value: { isDirty: true } });
			this.notify({ type: 'UNKNOWN' }); // do nothing
			await settled();
			this.notify({ type: PAYLOAD_MAPPING_NOTIFICATION.OPEN_ADVANCED_SETTINGS });
			await settled();
		}
		assert.ok(this.navigateToAdvancedSettings.calledWith(record.id), 'Advanced settings navigation called with integration id');
	});

	test('should save integration details with provided data', async function (assert) {
		const payload = {
			payloadMappings: { subject: { fields: [{ id: '1', source: 'subject', regex: '(.*)', template: '{{matchgroup1}}' }], main_template: '{{1}}' } },
			severityMappings: { ok: ['ok'], warning: ['warn'], critical: ['crit'], error: ['err'] },
			alertAggregationFields: ['subject'],
			isValid: true,
		};
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const successFlashSpy = spyFlashMessage('success');
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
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
		assert.ok(this.navigateToIntegrationsList.called, 'Navigate to integrations list called once');
	});

	test('should save integration details with provided data and redirect to service details', async function (assert) {
		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.currentRoute = {
			queryParams: {
				service_id: 1
			}
		};
		this.router.setupRouter();
		const payload = {
			payloadMappings: { subject: { fields: [{ id: '1', source: 'subject', regex: '(.*)', template: '{{matchgroup1}}' }], main_template: '{{1}}' } },
			severityMappings: { ok: ['ok'], warning: ['warn'], critical: ['crit'], error: ['err'] },
			alertAggregationFields: ['subject'],
			isValid: true,
		};
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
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

		assert.ok(this.navigateToServiceDetails.called, 'Navigate to integrations list called once');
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
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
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
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3 });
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
		stubCurrentAccount({ ...TEST_ACCOUNT, temp_features: ['itom_alert_custom_fields'] });
		const record = this.server.create('integration', { sourceName: 'Webhook', source_id: 5, payload_configuration_state: 3, payload: { hello: 'world' } });
		await renderComponent.call(this, record);
		assert.ok(manageIntegration.payloadPreview.preview.isPresent, 'Payload preview is present');
		assert.equal(manageIntegration.payloadPreview.preview.text, "{ \"hello\": \"world\" }", 'Payload preview content matches the record payload');
	});

	test('should save webhook with mapping', async function (assert) {
		const record = this.server.create('integration', {
			sourceName: 'Webhook',
			source_id: 5,
			payload: { test_key: 100 },
			payload_mappings: {
				message: { fields: [{ source: 'test_key' }] },
				severity: { fields: [{ source: 'test_key' }] },
				additional_info: [{ fields: [{ source: 'test_key' }] }],
				metric_name: { fields: [{ source: 'test_key' }] },
				resource: { fields: [{ source: 'test_key' }] }
			},
			severity_mappings: {
				ok: ['test'],
			},
			payload_labels: { test_key: 100 },
			mandatory_fields: {
				severity_mappings: {
					ok: true
				}
			},
			payload_configuration_state: 3,
			alert_aggregation_fields: ['metric_name', 'resource']
		}, 'withVersion2');

		await renderComponent.call(this, record);
		await manageIntegration.payloadMapping[1].row.addFieldBtn.click();
		await manageIntegration.payloadMapping[1].row.fieldSelectorModal.label[0].click();
		assert.equal(manageIntegration.payloadMapping[1].row.selectedLabels[0].label, 'test_key', 'Field mapper should have selected label');
		await manageIntegration.footer.save.click();
		assert.dom(manageIntegration.footer.save.scope).hasClass('disabled', 'Save button should be disabled');
	});

	test('should render manage integrations page with D42 feature enabled', async function (assert) {
		stubCurrentAccount({ 
			...TEST_ACCOUNT, 
			isD42Enabled: true,
			temp_features: [] 
		});
		const record = this.server.create('integration', {
			sourceName: 'Webhook',
			source_id: 5,
			payload_configuration_state: 3,
			payload_mappings: {
				message: { fields: [{ source: 'test_key' }] },
				severity: { fields: [{ source: 'test_key' }] }
			},
			severity_mappings: {
				ok: ['test'],
				warning: ['warn'],
				critical: ['crit'],
				error: ['err']
			},
			alert_aggregation_fields: ['message', 'severity']
		}, 'withVersion2');

		await renderComponent.call(this, record);

		assert.ok(manageIntegration.payloadMapping[1].row.isPresent, 'Edit Form payload mapping row is rendered');
		assert.equal(VIEW_INTEGRATION.pageTitle, this.model.name, "Integration with D42 enabled is rendered successfully");
		assert.equal(VIEW_INTEGRATION.integrationDesc, this.model.description, "Integration description with D42 enabled is rendered successfully");
	});
});
