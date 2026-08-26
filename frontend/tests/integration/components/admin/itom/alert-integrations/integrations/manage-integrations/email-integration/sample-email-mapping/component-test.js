import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { settled, render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { set } from "@ember/object";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import payloadInput from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/manage-integrations/payload-input';
import { PAYLOAD_CONFIG_STATUS, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';
import { setProperties } from "@ember/object";
import { jsonStringify } from 'freshservice/utils/common';

const TEST_USER = {
	privileges: ["manage_alerts"],
};

const TEST_ACCOUNT = {
	features: ["alert_management"],
	temp_features: []
};

const EMAIL_PAYLOAD = { from: 'sender@example.com', subject: 'hello fs', body_text: 'text body', body_html: 'html body' };

async function renderComponent(mode = PAYLOAD_CONSUMPTION_MODES.AUTO) {
	set(this, 'mode', mode);

	this.onPayloadChange = this.sinon.stub();

	await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::EditMonitoringTool::EditPayload::Email::EmailMapping
			@model={{this.integration}}
			@isMapEmailContentEnabled={{this.isMapEmailContentEnabled}}
			@formScope={{this.formScope}}
			@isSocketReady={{this.integrationDetailsRts.socketActionsRts.isConnected}}
			@mode={{this.mode}}
			@onModeChange={{this.onModeChange}}
			@toggleEmailMapping={{this.toggleEmailMapping}}
		/>`);
}

async function setupModel(status = PAYLOAD_CONFIG_STATUS.WAITING, payload = {}) {
	const integration = this.server.create('integration', {
		payload_configuration_state: status,
		email_sample_payload: payload,
		payload,
		pending_payload: payload
	}, 'withEmail');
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

module('Integration | Component | admin/itom/alert-integrations/manage-integrations/email-integration/sample-email-mapping', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		this.sinon = getSinonContext();
		this.formScope = { showErrorMessage: false };

		this.store = this.owner.lookup('service:store');
		this.payloadAwaiterRts = this.owner.lookup('service:sockets.alert-integration.payload-awaiter-rts');
		this.integrationDetailsRts = this.owner.lookup('service:sockets.alert-integration.integration-details-rts');

		this.isMapEmailContentEnabled = true;
		this.toggleEmailMapping = this.sinon.stub();
		this.onModeChange = this.sinon.stub();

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

	test('it should render email integration with manual mode', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING, {});

		await renderComponent.call(this, PAYLOAD_CONSUMPTION_MODES.MANUAL);

		await payloadInput.mode.manual.click();

		assert.ok(payloadInput.from.isVisible, 'From textbox is visible');
		await payloadInput.from.fillIn(EMAIL_PAYLOAD.from);
		assert.equal(payloadInput.from.value, EMAIL_PAYLOAD.from, 'From is set correctly');

		assert.ok(payloadInput.subject.isVisible, 'Subject textbox is visible');
		await payloadInput.subject.fillIn(EMAIL_PAYLOAD.subject);
		assert.equal(payloadInput.subject.value, EMAIL_PAYLOAD.subject, 'Subject is set correctly');

		assert.ok(payloadInput.textarea.isVisible, 'Textarea is visible');
		await payloadInput.textarea.fillIn(EMAIL_PAYLOAD.body_text);
		assert.equal(payloadInput.textarea.value, EMAIL_PAYLOAD.body_text, 'Payload is set correctly');
	});

	test('it should render email integration with auto mode by default', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);
		await renderComponent.call(this, PAYLOAD_CONSUMPTION_MODES.AUTO);
		await settled();
		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.email.send_sample_payload'), 'Description is correct');
	});

	test('it should render textarea on auto mode if payload is already received', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.RECEIVED, EMAIL_PAYLOAD);

		await renderComponent.call(this);

		assert.ok(payloadInput.from.isVisible, 'From textbox is visible');
		assert.equal(payloadInput.from.value, EMAIL_PAYLOAD.from, 'From is set correctly');
		assert.ok(payloadInput.subject.isVisible, 'Subject textbox is visible');
		assert.equal(payloadInput.subject.value, EMAIL_PAYLOAD.subject, 'Subject is set correctly');
		assert.ok(payloadInput.textarea.isVisible, 'Textarea is visible');
		assert.equal(payloadInput.textarea.value, EMAIL_PAYLOAD.body_text, 'Payload is set correctly');
	});

	test('it should await for payload when tried again after a successful receipt', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.RECEIVED, EMAIL_PAYLOAD);
		await renderComponent.call(this);

		await payloadInput.retry.click();

		assert.ok(payloadInput.textarea.isHidden, 'Textarea is hidden');
		assert.equal(payloadInput.dataAwaiter.description.text, this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.email.send_sample_payload'), 'Description is correct');
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.WAITING, 'Payload status is set to waiting');
	});

	test('it should receive a valid message from socket', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);

		const socketResponse = getSocketResponse.call(this, EMAIL_PAYLOAD, PAYLOAD_CONFIG_STATUS.RECEIVED);
		setProperties(this.payloadAwaiterRts, {
			subscribePayloadAwaiterChannel: function(callback) {
				callback(socketResponse);
			}
		});

		await renderComponent.call(this, PAYLOAD_CONSUMPTION_MODES.AUTO);
		await settled();
		assert.deepEqual(this.integration.unsavedEmailPayload.serialize(), EMAIL_PAYLOAD, 'Payload is set correctly');
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.RECEIVED, 'Payload state is changed to received');
	});

	test('it should not receive an invalid message from socket', async function(assert) {
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING);

		const socketResponse = getSocketResponse.call(this, EMAIL_PAYLOAD, PAYLOAD_CONFIG_STATUS.RECEIVED, 10000); // sending to invalid integration id
		setProperties(this.payloadAwaiterRts, {
			subscribePayloadAwaiterChannel: function(callback) {
				callback(socketResponse);
			},
		});

		await renderComponent.call(this, PAYLOAD_CONSUMPTION_MODES.AUTO);
		assert.equal(this.integration.payloadConfigurationState, PAYLOAD_CONFIG_STATUS.WAITING, 'Payload state remains same as waiting');
	});

	test('it should switch to auto and manual mode', async function(assert) {
		this.onModeChange = this.sinon.stub();
		await setupModel.call(this, PAYLOAD_CONFIG_STATUS.WAITING, {});

		await renderComponent.call(this, PAYLOAD_CONSUMPTION_MODES.AUTO);

		assert.ok(document.querySelector(payloadInput.mode.auto.scope).checked, 'Auto mode is selected');
		await payloadInput.mode.manual.click();
		assert.ok(document.querySelector(payloadInput.mode.manual.scope).checked, 'Manual mode is selected');
		assert.ok(this.onModeChange.calledWith(PAYLOAD_CONSUMPTION_MODES.MANUAL), 'onModeChange is called with manual mode');
	});
});
