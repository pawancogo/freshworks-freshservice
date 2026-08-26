import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { set } from "@ember/object";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import payloadInput from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/payload-input';
import { PAYLOAD_CONFIG_STATUS } from 'freshservice/constants/ams/integration';
import { setProperties } from "@ember/object";
import { jsonStringify } from 'freshservice/utils/common';

const TEST_USER = {
	privileges: ["manage_alerts"],
};

const TEST_ACCOUNT = {
	features: ["alert_management"]
};

async function renderComponent(mode = 'auto') {
	set(this, 'mode', mode);
	this.onModeChange = (newMode) => {
		set(this, 'mode', newMode);
	};

	this.onPayloadChange = this.sinon.stub();

	await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::EditMonitoringTool::EditPayload::Webhook::Form
			@model={{this.integration}}
			@isSocketReady={{this.integrationDetailsRts.socketActionsRts.isConnected}}
			@mode={{this.mode}}
			@onModeChange={{this.onModeChange}}
			@onPayloadChange={{this.onPayloadChange}}
		/>`);
}

async function setupModel(status = PAYLOAD_CONFIG_STATUS.WAITING, payload = null) {
	const integration = this.server.create('integration', {
		payload_configuration_state: status,
		payload,
		pending_payload: payload
	}, 'withWebhook');
	this.integration = await this.store.findRecord('integration', integration.id);
}

function getSocketResponse(payload, status, integrationId = this.integration.id) {
	if (integrationId === this.integration.id) {
		this.server.payloadConfigState = status;
		this.server.pendingPayload = payload;
	}
	return {
		msg: jsonStringify({
			payload: jsonStringify({
				extra: jsonStringify({
					status: `${status}`,
					payload: jsonStringify(payload)
				}),
				object: `${integrationId}`
			})
		})
	}
}

module('Integration | Component | admin/itom/alert-integrations/integrations/edit-monitoring-tool/edit-payload/webhook/form', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.sinon = getSinonContext();

		this.store = this.owner.lookup('service:store');
		this.payloadAwaiterRts = this.owner.lookup('service:sockets.alert-integration.payload-awaiter-rts');
		this.integrationDetailsRts = this.owner.lookup('service:sockets.alert-integration.integration-details-rts');

		setProperties(this.integrationDetailsRts, {
			_socketActionsRts: { isConnected: true, isInited: true }
		});

		setProperties(this.payloadAwaiterRts, {
			isSubscribed: true,
			socketActionsRts: { isInited: true },
			subscribePayloadAwaiterChannel: this.sinon.stub(),
			unSubscribePayloadAwaiterChannel: this.sinon.stub()
		});
	});

	test('it should render webhook integration with manual mode', async function(assert) {
		await setupModel.call(this);

		await renderComponent.call(this, 'manual');

		await payloadInput.textarea.fillIn('{"key": "value"}');
		assert.ok(payloadInput.textarea.isVisible, 'Textarea is visible');
		assert.equal(payloadInput.error.text, '', 'Error message does not exists');
	});

	test('it should throw error if entered json is invalid (manual)', async function(assert) {
		await setupModel.call(this);
		await renderComponent.call(this, 'manual');

		await payloadInput.textarea.fillIn('invalid json');
		assert.equal(payloadInput.error.text, this.intl.t('fs.validation.invalid_json'));
		await payloadInput.textarea.fillIn('');
		assert.equal(payloadInput.error.text, 'This field can\'t be blank');

		await payloadInput.textarea.fillIn('[]');
		assert.equal(payloadInput.error.text, this.intl.t('fs.ams.admin.integration.validation.array_not_allowed'));

		await payloadInput.textarea.fillIn('{}');
		assert.equal(payloadInput.error.text, this.intl.t('fs.validation.invalid_json'));
	});

	test('it should render webhook integration with auto mode by default', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);

		await renderComponent.call(this, 'auto');

		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.send_sample_payload'), 'Description is correct');
	});

	test('it should render textarea on auto mode if payload is already received', async function(assert) {
		const payload = { key: 'value' };
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.RECEIVED, payload);

		await renderComponent.call(this);
		assert.ok(payloadInput.textarea.isVisible, 'Textarea is visible');
		assert.equal(payloadInput.textarea.value, jsonStringify(payload, null, 2), 'Payload is set correctly');
	});

	test('it should await for payload when tried again after a successful receipt', async function(assert) {
		const payload = { key: 'value' };
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.RECEIVED, payload);
		await renderComponent.call(this);

		await payloadInput.retry.click();

		assert.ok(payloadInput.textarea.isHidden, 'Textarea is hidden');
		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.send_sample_payload'), 'Description is correct');
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.WAITING, 'Payload status is set to waiting');
	});

	test('it should throw error if received payload has invalid json error (auto)', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.BAD_REQUEST);
		await renderComponent.call(this, 'auto');

		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.ensure_valid_json'));
	});

	test('it should throw error if received payload has authorization error (auto)', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.UNAUTHORIZED);
		await renderComponent.call(this, 'auto');

		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.ensure_header'));
	});

	test('it should set back to waiting mode on try again', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.UNAUTHORIZED);
		await renderComponent.call(this, 'auto');
		await payloadInput.dataAwaiter.tryAgain.click();
		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.send_sample_payload'));
	});

	test('it should receive a valid message from socket', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);
		const payload = {
			key1: 'value1',
			key2: 'value2'
		};
		const socketResponse = getSocketResponse.call(this, payload, PAYLOAD_CONFIG_STATUS.RECEIVED);
		setProperties(this.payloadAwaiterRts, {
			subscribePayloadAwaiterChannel: function(callback) {
				callback(socketResponse);
			}
		});

		await renderComponent.call(this, 'auto');
		assert.deepEqual(JSON.parse(this.integration.webhookSamplePayload), payload, 'Payload is set correctly');
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.RECEIVED, 'Payload state is changed to received');
	});

	test('it should receive an invalid message from socket', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);
		const socketResponse = getSocketResponse.call(this, {}, PAYLOAD_CONFIG_STATUS.UNAUTHORIZED);
		setProperties(this.payloadAwaiterRts, {
			subscribePayloadAwaiterChannel: function(callback) {
				callback(socketResponse);
			},
		});

		await renderComponent.call(this, 'auto');
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.UNAUTHORIZED, 'Payload state is changed to unauthorized');
	});

	test('it should not receive an invalid message from socket', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);
		const payload = jsonStringify({
			key1: 'value1',
			key2: 'value2'
		});
		const socketResponse = getSocketResponse.call(this, payload, PAYLOAD_CONFIG_STATUS.RECEIVED, 10000);
		setProperties(this.payloadAwaiterRts, {
			subscribePayloadAwaiterChannel: function(callback) {
				callback(socketResponse);
			},
		});

		await renderComponent.call(this, 'auto');
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.WAITING, 'Payload state remains same as waiting');
	});
});
