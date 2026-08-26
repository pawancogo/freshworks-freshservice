import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';

import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { settled } from '@ember/test-helpers';

import ENV from 'freshservice/config/environment';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import RenderVueComponentPages from 'freshservice/tests/pages/common/vue-render-component';

module('Integration | Component | render-vue-component', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();

		this.domElementSelector = 'test-vue-component';
		this.componentName = 'TestVueComponent';
		this.componentProps = { customFlag: true };
		this.messageCallback = null;
		this.eventLifecycleCallback = () => {};
		this.devMode = false;
		this.remoteFail = false;

		this.evalStub = this.sinon.stub(window, 'eval');
		this.consoleErrorStub = this.sinon.stub(window.console, 'error');
		this.remoteFailureObj = new Error('remoteEntry fail');

		this.renderComponentArgs = [];
		this.ENV_DEFAULT = ENV.environment;
		this.remoteEntryStub = {
			get: this.sinon.stub().resolves(() => {
				return {
					default: (args) => {
						this.renderComponentArgs.push(args);
					}
				};
			}),
			init: this.sinon.stub().resolves(),
		};

		this.evalStub.callsFake((args) => {
			if (args.includes('remoteEntry')) {
				if (this.remoteFail) {
					throw this.remoteFailureObj;
				} else {
					return this.remoteEntryStub;
				}
			}
		});

		this.overrideArguments = (optionsToOverride) => {
			if (optionsToOverride) setProperties(this, optionsToOverride);
		};

		this.renderComponent = async (overrideOptions = null) => {
			this.overrideArguments(overrideOptions);
			await render(hbs`
				<RenderVueComponent
					@domElementSelector={{this.domElementSelector}}
					@moduleName={{this.moduleName}}
					@componentName={{this.componentName}}
					@props={{this.componentProps}}
					@messageCallback={{this.messageCallback}}
					@eventLifecycleCallback={{this.eventLifecycleCallback}}
					@devMode={{this.devMode}}
				/>
			`);
		};
	});

	hooks.afterEach(function () {
		this.evalStub.restore();
		this.consoleErrorStub.restore();
		ENV.environment = this.ENV_DEFAULT;
	});

	test('it renders vue component in dev mode', async function (assert) {
		ENV.environment = 'development';
		await this.renderComponent({ devMode: true });
		await settled();

		// In dev mode, should use the dev URL
		assert.ok(
			this.evalStub.calledWith(
				`import('https://tenant1.mylocalcmdb.com/remoteEntry.js')`
			),
			'Expected dev remoteEntry.js is imported'
		);
		assert.ok(
			RenderVueComponentPages.renderWrapperPresent,
			'Expected vue render wrapper is present'
		);
	});

	test('it renders vue component in prod mode', async function (assert) {
		ENV.environment = 'production';
		window.D42_URL = 'http://127.0.0.1/spa_assets/remoteEntry-test-branch.js';

		await this.renderComponent();
		await settled();

		assert.ok(this.evalStub.calledWithExactly(`import('http://127.0.0.1/spa_assets/remoteEntry-test-branch.js')`), 'Expected remoteEntry.js is imported');
		assert.ok(
			RenderVueComponentPages.renderWrapperPresent,
			'Expected vue render wrapper is present'
		);
	});

	test('it fails to load remoteEntry in dev mode', async function (assert) {
		ENV.environment = 'development';
		await this.renderComponent({ devMode: true, remoteFail: true });
		await settled();

		assert.ok(
			this.consoleErrorStub.calledWith(`[Vue] Error loading component: ${this.componentName}`),
			'Expected error message is logged for remoteEntry'
		);
	});

	test('it fails to load remoteEntry in prod mode', async function (assert) {
		ENV.environment = 'production';
		window.D42_URL = 'http://127.0.0.1/spa_assets/remoteEntry-undefined.js';

		await this.renderComponent({ remoteFail: true });
		await settled();

		assert.ok(
			this.consoleErrorStub.calledWith(`[Vue] Error loading component: ${this.componentName}`),
			'Expected error message is logged for remoteEntry'
		);
	});

	test('it renders vue component with message & lifecycle callback', async function (assert) {
		this.messageData = null;
		// this.eventLifecycleCallback = this.sinon.stub();
		const messageText = 'Vue App Initiated';
		this.messageCallback = (data) => { this.messageData = data; };
		await this.renderComponent({ messageCallback: this.messageCallback, eventLifecycleCallback: this.eventLifecycleCallback });
		await settled();

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: {
				type: 'fs-vue-mfe-init',
				domElementSelectorId: `#${this.domElementSelector}`,
			},
			ports: [channel.port2],
		});

		await window.dispatchEvent(event);

		// Simulate a message from the Vue component
		await channel.port1.postMessage({
			action: 'app-init',
			payload: { message: messageText, domElementSelectorId: `#${this.domElementSelectorId}` },
		});

		await settled();

		// assert.equal(this.eventLifecycleCallback.callCount, 1, 'Expected eventLifecycleCallback action is called');
		assert.equal(
			this.messageData.action,
			'app-init',
			'Expected action received by callback'
		);
		assert.equal(
			this.messageData.payload.message,
			messageText,
			'Expected message received by callback'
		);
	});

	test('it does not process message when the message event type does not match', async function (assert) {
		this.messageData = null;
		this.messageCallback = this.sinon.stub();
		await this.renderComponent({ messageCallback: this.messageCallback });
		await settled();

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: {
				type: 'different-type',
				domElementSelectorId: `#${this.domElementSelector}`,
			},
			ports: [channel.port2],
		});

		await window.dispatchEvent(event);
		await settled();

		assert.equal(
			this.messageCallback.callCount,
			0,
			'Expected message callback is not called'
		);
	});

	test('it does not process message when the domElementSelector does not match', async function (assert) {
		this.messageData = null;
		this.messageCallback = this.sinon.stub();
		await this.renderComponent({ messageCallback: this.messageCallback });
		await settled();

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: {
				type: 'fs-vue-mfe-init',
				domElementSelectorId: '#some-random-class',
			},
			ports: [channel.port2],
		});

		await window.dispatchEvent(event);
		await settled();

		assert.equal(
			this.messageCallback.callCount,
			0,
			'Expected message callback is not called'
		);
	});

	test('messageListener correctly handles vue host message', async function (assert) {
		// Test for line 63-67, 72-73, 75
		await this.renderComponent();
		await settled();

		this.overrideArguments({
			messageCallback: () => {}
		});

		// Test callback message
		let callbackData = null;
		this.overrideArguments({
			messageCallback: (data) => { callbackData = data; }
		});

		// Create a MessageChannel for testing port communication
		const channel = new MessageChannel();

		// Create event for messageListener to handle
		const event = new MessageEvent('message', {
			data: {
				type: 'fs-vue-mfe-init',
				domElementSelectorId: `#${this.domElementSelector}`,
			},
			ports: [channel.port1],
		});

		// Simulate receiving message from Vue component
		await window.dispatchEvent(event);
		await settled();

		// Simulate component mounted message
		channel.port2.onmessage = () => {};
		await channel.port2.postMessage({ action: 'componentMounted' });
		await settled();

		await channel.port2.postMessage({ data: 'test-data' });
		await settled();

		assert.ok(callbackData, 'messageCallback is called with data');
	});

	test('it properly destroys message listener', async function (assert) {
		// Test for line 94
		await this.renderComponent();
		await settled();

		// Create a MessageChannel for testing port communication
		const channel = new MessageChannel();

		let postMessageCalled = false;
		channel.port1.postMessage = () => {
			postMessageCalled = true;
		};

		// Create event for messageListener to handle
		const event = new MessageEvent('message', {
			data: {
				type: 'fs-vue-mfe-init',
				domElementSelectorId: `#${this.domElementSelector}`,
			},
			ports: [channel.port1],
		});

		// Simulate receiving message from Vue component
		await window.dispatchEvent(event);

		await render(hbs``);

		assert.true(postMessageCalled, 'unmount message is sent to port');
	});

	test('it adds message listener to parent window when rendered in iframe', async function (assert) {
		// Save original window.parent reference
		const originalParent = window.parent;
		
		// Mock window.parent to simulate iframe context (window !== window.parent)
		const mockParentAddEventListener = this.sinon.stub();
		Object.defineProperty(window, 'parent', {
			value: { addEventListener: mockParentAddEventListener, removeEventListener: this.sinon.stub() },
			writable: true,
			configurable: true
		});

		await this.renderComponent();
		await settled();

		assert.true(mockParentAddEventListener.calledWith('message'), 'message listener added to parent window');

		// Restore original window.parent
		Object.defineProperty(window, 'parent', { value: originalParent, writable: true, configurable: true });
	});
});
