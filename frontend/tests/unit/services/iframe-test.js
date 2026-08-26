import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Service | iframe', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	let service,
		sinon,
		channelName = 'assetAssociation',
		origin = window.location.origin;

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		service = this.owner.lookup('service:iframe');
		stubCurrentAccount();
	});

	test('should be able to send iframe event to parent window', async function (assert) {
		service.registerIframeEvent(channelName, {});
		const postMessageEvent = sinon.spy(window.parent, 'postMessage'),
			expectedPayload = {
				action: 'updated',
				channel: channelName,
				payload: { testing: 'updated' }
			};
		service.triggerEvent('updated', { testing: 'updated' });
		assert.ok(postMessageEvent.calledOnceWithExactly(expectedPayload, origin), 'Event is sent to parent window');
	});

	test('should be able to receive event from parent window', async function(assert) {
		const onIframeOpen = sinon.spy();
		service.registerIframeEvent(channelName, {
			open: onIframeOpen
		});
		service.onIframeEvent({ // will be called from parent window
			origin: origin,
			data: {
				channel: channelName,
				action: 'open',
				payload: { testing: 'open' }
			}
		});
		assert.ok(onIframeOpen.calledOnceWithExactly({ testing: 'open' }), 'Event is received from parent window');
	});

	test('should throw validation error if unsupported event is passed', async function (assert) {
		service.registerIframeEvent(channelName, {
			open: () => {}
		});
		assert.throws(() => {
			service.onIframeEvent({
				origin: origin,
				data: {
					channel: channelName,
					action: 'unSupportedEvent',
					payload: { testing: 'open' }
				}
			});
		}, new Error('Event :: unSupportedEvent is not valid'), 'Validation error is thrown for unsupported event');
	});

	test('should throw validation error if unsupported event/namespace is passed', async function (assert) {
		assert.throws(() => {
			service.registerIframeEvent(channelName, {
				opened: () => {}
			});
		}, new Error('Register Event :: opened is not valid'), 'Validation error is thrown for unsupported event');

		assert.throws(() => {
			service.registerIframeEvent('unSupportedChannel', {
				open: () => {}
			});
		}, new Error('Invalid :: unSupportedChannel is not a valid channelNamespace'), 'Validation error is thrown for unsupported channelNamespace');
	});

	test('should not process event if origin is not same as window.location.origin', async function (assert) {
		const onIframeOpen = sinon.spy();
		service.registerIframeEvent(channelName, {
			open: onIframeOpen
		});
		service.onIframeEvent({ // will be called from parent window
			origin: 'https://www.google.com',
			data: {
				channel: channelName,
				action: 'open',
				payload: { testing: 'open' }
			}
		});
		assert.ok(onIframeOpen.notCalled, 'Event is not received from parent window');
	});

	test('should be able to destroy iframe events', async function (assert) {
		const removeEventListener = sinon.spy(window, 'removeEventListener');
		service.registerIframeEvent(channelName, {
			open: () => {}
		});
		service.destroyIframeEvents();
		assert.equal(service.channelNamespace, null, 'channelNamespace is reset');
		assert.deepEqual(service.iframeEvents, {}, 'iframeEvents is reset');
		assert.ok(removeEventListener.calledWithExactly('message', service.onIframeEvent), 'Event listerner is removed');
	});

});
