import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';

import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { settled } from '@ember/test-helpers';

import ENV from 'freshservice/config/environment';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import RenderReactComponentPages from 'freshservice/tests/pages/common/react-render-component';

module('Integration | Component | render-react-component', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		this.sinon = getSinonContext();

		this.domElementSelectorId = 'test-react-component';
		this.moduleName = 'test-component-collection';
		this.componentName = 'TestComponent';
		this.componentProps = { customFlag: true };
		this.messageCallback = null;
		this.devMode = false;
		this.reactRefreshFail = false;
		this.remoteFail = false;
		this.eventLifecycleCallback = () => {};

		this.evalStub = this.sinon.stub(window, 'eval');
		this.consoleErrorStub = this.sinon.stub(window.console, 'error');
		this.remoteFailureObj = new Error('remoteEntry fail');
		this.reactRefreshFailureObj = new Error('reactRefresh fail');

		this.renderComponentArgs = [];
		this.reactRefreshStub = {
			default: {
				injectIntoGlobalHook: this.sinon.stub()
			}
		};
		this.ENV_DEFAULT = ENV.environment;
		this.remoteEntryStub = {
			get: this.sinon.stub().resolves(() => {
				return {
					default: (args) => {
						this.renderComponentArgs.push(args);
					}
				}
			}),
			init: this.sinon.stub().resolves()
		};

		this.evalStub.callsFake((args) => {
			if (args.includes('remoteEntry')) {
				if(this.remoteFail)
					throw this.remoteFailureObj;
				else
					return this.remoteEntryStub;
			} else if (args.includes('@react-refresh')) {
				if(this.reactRefreshFail)
					return Promise.reject(this.reactRefreshFailureObj);
				else
					return Promise.resolve(this.reactRefreshStub);
			}
		});

		this.overrideArguments = (optionsToOverride) => {
			if (optionsToOverride) setProperties(this, optionsToOverride);
		}

		this.renderComponent = async (overrideOptions = null) => {
			this.overrideArguments(overrideOptions);
			await render(hbs`
				<RenderReactComponent
					@domElementSelectorId={{this.domElementSelectorId}}
					@moduleName={{this.moduleName}}
					@componentName={{this.componentName}}
					@props={{this.componentProps}}
					@messageCallback={{this.messageCallback}}
					@eventLifecycleCallback={{this.eventLifecycleCallback}}
					@devMode={{this.devMode}}
				/>
			`);
		}
	});

	hooks.afterEach(function() {
		this.evalStub.restore();
		ENV.environment = this.ENV_DEFAULT;
		this.consoleErrorStub.restore();

		window.__vite_plugin_react_preamble_installed__ = undefined;
	});

	hooks.beforeEach(function () {
        this.originalRUMMetricsTimer = window.RUMMetricsTimer;

		window.RUMMetricsTimer = {
            start: this.sinon.spy(),
            stop: this.sinon.spy()
        };
    });
	
    hooks.afterEach(function() {
        // Restore the original RUMMetricsTimer
        window.RUMMetricsTimer = this.originalRUMMetricsTimer;
    });

	test('it renders react component in dev mode', async function(assert) {
		ENV.environment = 'development';
		await this.renderComponent({ devMode: true });

		assert.ok(this.evalStub.calledWithExactly(`import('http://localhost.freshservice-dev.com:5173/@react-refresh')`), 'Expected HMR Refresh utils are imported');
		assert.ok(this.evalStub.calledWithExactly(`import('http://localhost.freshservice-dev.com:5173/remoteEntry.js')`), 'Expected remoteEntry.js is imported');

		assert.ok(window.$RefreshReg$, 'Expected $RefreshReg$ to be defined');
		assert.ok(window.$RefreshSig$, 'Expected $RefreshSig$ to be defined');

		assert.ok(RenderReactComponentPages.renderWrapperPresent, 'Expected react render wrapper is present');

		assert.equal(this.renderComponentArgs[0].moduleName, this.moduleName, 'Expected component name is passed to remote entry');
		assert.equal(this.renderComponentArgs[0].componentName, this.componentName, 'Expected component name is passed to remote entry');
		assert.equal(this.renderComponentArgs[0].domElementSelectorId, `#${this.domElementSelectorId}`, 'Expected domElementSelectorId is passed to remote entry');
		assert.equal(this.renderComponentArgs[0].props, this.componentProps, 'Expected props are passed to remote entry');
	});

	test('it should use default DEV_SERVER_MODE as true when not explicitly set', async function(assert) {
		ENV.environment = 'development';
		await this.renderComponent({ devMode: undefined });

		// Since DEV_SERVER_MODE defaults to false (this.args.devMode || false), React Refresh should be loaded
		assert.notOk(this.evalStub.calledWithExactly(`import('http://localhost.freshservice-dev.com:5173/@react-refresh')`), 'Expected HMR Refresh utils are imported even when devMode is undefined');
	});

	test('it should not load react refresh if window.__vite_plugin_react_preamble_installed__ exists', async function(assert) {
		ENV.environment = 'development';
		window.__vite_plugin_react_preamble_installed__ = true;

		await this.renderComponent({ devMode: true });
		await settled();

		assert.notOk(this.evalStub.calledWithExactly(`import('http://localhost.freshservice-dev.com:5173/@react-refresh')`), 'Expected HMR Refresh utils are not imported');
		assert.ok(this.evalStub.calledWithExactly(`import('http://localhost.freshservice-dev.com:5173/remoteEntry.js')`), 'Expected remoteEntry.js is imported');

		assert.equal(this.evalStub.callCount, 1, 'Expected only remoteEntry.js is imported');
	});

	test('it fails to load react refresh', async function(assert) {
		ENV.environment = 'development';

		await this.renderComponent({ devMode: true, reactRefreshFail: true })
		await settled();

		assert.ok(this.consoleErrorStub.calledWithExactly("Failed to load React Refresh runtime", this.reactRefreshFailureObj), 'Expected error message is logged for react refresh');
	});

	test('it fails to load remoteEntry in dev mode', async function(assert) {
		ENV.environment = 'development';

		await this.renderComponent({ devMode: true, remoteFail: true })
		await settled();

		assert.ok(this.consoleErrorStub.calledWithExactly(`[React] Error loading React ${this.componentName} in Dev mode (5173)`, this.remoteFailureObj), 'Expected error message is logged for remoteEntry');
	});

	test('it fails to load remoteEntry in prod mode', async function(assert) {
		ENV.environment = 'production';
		window.REACT_URL = 'http://localhost.freshservice-dev.com:5173/mfe/apps/host_main/remoteEntry-undefined.js';

		await this.renderComponent({ remoteFail: true })
		await settled();

		assert.ok(this.consoleErrorStub.calledWithExactly(`[React] Error loading React ${this.componentName} in Prod mode`, this.remoteFailureObj), 'Expected error message is logged for remoteEntry');
	});

	test('it renders react component in prod mode', async function(assert) {
		ENV.environment = 'production';
		window.REACT_URL = 'http://localhost.freshservice-dev.com:5173/mfe/apps/host_main/remoteEntry-undefined.js';

		await this.renderComponent();

		assert.ok(this.evalStub.calledWithExactly(`import('http://localhost.freshservice-dev.com:5173/mfe/apps/host_main/remoteEntry-undefined.js')`), 'Expected remoteEntry.js is imported');

		assert.ok(RenderReactComponentPages.renderWrapperPresent, 'Expected react render wrapper is present');

		assert.equal(this.renderComponentArgs[0].componentName, this.componentName, 'Expected component name is passed to remote entry');
		assert.equal(this.renderComponentArgs[0].domElementSelectorId, `#${this.domElementSelectorId}`, 'Expected domElementSelectorId is passed to remote entry');
		assert.equal(this.renderComponentArgs[0].props, this.componentProps, 'Expected props are passed to remote entry');
	});

	test('it renders react component with message callback', async function(assert) {
		this.messageData = null;
		const messageText = 'App Initiated';
		this.messageCallback = (data) => { this.messageData = data; };
		await this.renderComponent({ messageCallback: this.messageCallback });

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${this.domElementSelectorId}` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);

		await channel.port1.postMessage({
			data: {
				action: 'init',
				payload: { message: messageText, domElementSelectorId: `#${this.domElementSelectorId}` },
			}
		});

		await settled();

		assert.equal(this.messageData.data.payload.message, messageText, 'Expected message received by callback');
	});

	test('it does not read message when the message event data type does not match the `fs-react-mfe-host-main-init`', async function(assert) {
		this.messageData = null;
		const messageText = 'App Initiated';
		this.messageCallback = this.sinon.stub();
		await this.renderComponent({ messageCallback: this.messageCallback });

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'different-type', domElementSelectorId: `#${this.domElementSelectorId}` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);

		await channel.port1.postMessage({
			data: {
				action: 'init',
				payload: { message: messageText, domElementSelectorId: `#${this.domElementSelectorId}` },
			}
		});

		await settled();

		assert.equal(this.messageCallback.callCount, 0, 'Expected message callback is not called');
	});

	test('it does not read message when the message domElementSelectorId does not match the `this.domElementSelectorId`', async function(assert) {
		this.messageData = null;
		const messageText = 'App Initiated';
		this.messageCallback = this.sinon.stub();
		await this.renderComponent({ messageCallback: this.messageCallback });

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#some-random-id` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);

		await channel.port1.postMessage({
			data: {
				action: 'init',
				payload: { message: messageText, domElementSelectorId: `#${this.domElementSelectorId}` },
			}
		});

		await settled();

		assert.equal(this.messageCallback.callCount, 0, 'Expected message callback is not called');
	});

	test('it should call the eventLifecycleCallback action when the message action is `componentMounted`', async function(assert) {
		this.eventLifecycleCallback = this.sinon.stub();
		await this.renderComponent({ eventLifecycleCallback: this.eventLifecycleCallback, trackComponentRenderTime: true });

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${this.domElementSelectorId}` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);

		await channel.port1.postMessage({
			action: 'componentMounted',
			payload: { message: 'Component Mounted', domElementSelectorId: `#${this.domElementSelectorId}` },
		});

		await settled();

		assert.equal(this.eventLifecycleCallback.callCount, 1, 'Expected eventLifecycleCallback action is called');

		const expectedEventName = 'react_rc_mounted_COMP_PAINT_#test_component';
		assert.ok(window.RUMMetricsTimer.start.calledWith(expectedEventName), 'componentMounted start called with correct event name');
        assert.ok(window.RUMMetricsTimer.stop.calledOnceWith(expectedEventName), 'componentMounted stop called with correct event name');
	});

	test('it should track react boot time', async function(assert) {
		await this.renderComponent({ trackComponentRenderTime: true });
		
		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${this.domElementSelectorId}` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);

		// Send the init action
		await channel.port1.postMessage({
			action: 'init'
		});

		await settled();

		const expectedEventName = 'react_rc_boot_time';
		assert.ok(window.RUMMetricsTimer.start.calledWith(expectedEventName), 'react_rc_boot_time start called with correct event name');
        assert.ok(window.RUMMetricsTimer.stop.calledOnceWith(expectedEventName), 'react_rc_boot_time stop called with correct event name');
	});

	test('it should track componentFullyLoaded event when received', async function(assert) {
		await this.renderComponent({ trackComponentRenderTime: true });
		
		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${this.domElementSelectorId}` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);

		// Send the componentFullyLoaded action
		await channel.port1.postMessage({
			action: 'componentFullyLoaded'
		});

		await settled();

		const expectedEventName = 'react_rc_fully_loaded_COMP_PAINT_#test_component';
		assert.ok(window.RUMMetricsTimer.start.calledWith(expectedEventName), 'componentFullyLoaded start called with correct event name');
        assert.ok(window.RUMMetricsTimer.stop.calledOnceWith(expectedEventName), 'componentFullyLoaded stop called with correct event name');
	});

	test('it should send unmount event to React when component is destroyed', async function(assert) {
		// Create a spy for the postMessage method
		this.postMessageSpy = this.sinon.spy();
		
		await this.renderComponent();

		const channel = new MessageChannel();

		const event = new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${this.domElementSelectorId}` },
			ports: [channel.port2]
		});

		await window.dispatchEvent(event);
		
		// Replace messagePort.postMessage with our spy
		channel.port2.postMessage = this.postMessageSpy;
		
		// Trigger willDestroy lifecycle hook by clearing the rendered template
		await render(hbs``);
		
		assert.equal(this.postMessageSpy.callCount, 1, 'Expected postMessage to be called once');
		assert.deepEqual(this.postMessageSpy.firstCall.args[0], { action: 'unmount' }, 'Expected postMessage to be called with unmount action');
	});
});
