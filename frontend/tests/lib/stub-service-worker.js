import { getSinonContext } from 'freshservice/tests/lib/sinon-context';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';

/**
 * stubServiceWorker
 * 
 * @description 
 * 		Stubs the service worker layer to mock the APIs present with optionals params
 * @param {Object} _options {skip, skipRegistration, withController}
 * 	- 'skip'						 (false) : set true to delete sw on navigator object
 *  - 'skipRegistration' (false) : set true to skip registration
 * 	- 'withController'	 (false) : set true to have controller object set
 * 	- 'postCallback'		 (null)  : custom callback fn to inspect the message received via 'sw.postMessage()'
 */
const stubServiceWorker = (_options = {}) => {

	if (_options.skip) {
		delete window.navigator.serviceWorker;
		return;
	}

	const sinon = getSinonContext();
	const stub = sinon?.stub();

	const fakeCacheResponseMap = {
		'/api/_/bootstrap/agents_groups': agentGroups,
		'/api/_/ticket_form_fields': ticketFormFields
	};

	class MockServiceWorkerContainer extends EventTarget {
		controller = null;
		onmessage = stub;
		register = stub;
		ready = Promise.resolve(true);
		
		getRegistration = () =>
			_options.skipRegistration
				? Promise.reject()
				: Promise.resolve(new MockServiceWorkerRegistration());
		
		controller = _options.withController ? new MockServiceWorker() : null;
	}

	class MockServiceWorkerRegistration extends EventTarget {
		scope = '';
		installing = null;
		waiting = null;
		active = new MockServiceWorker();
		update = stub;
		unregister = stub;
	}

	class MockServiceWorker extends EventTarget {
		scriptURL = 'https://dummy.com/a/sw.js';
		state = 'installed'; // ('parsed' | 'installing' | 'installed' | 'activating' | 'activated' | 'redundant')

		// Fake method that will get invoked on the client side to post message into SW
		// Simulates 'self.addEventListener('message', (event) => {})' from the actual SW add-on
		postMessage = (message) => {
			const { type, triggeredFrom } = message;

			if (type === 'custom-put') {

				// Fake 'put' into SW cache happens...followed by posting msg (along with the exact data received) back to the client
				this._postMessageBack({ data: message, triggeredFrom: triggeredFrom});

			} else if (type === 'custom-fetch') {

				// Fake 'fetch' from SW cache happens...followed by posting msg (after fetching data) back to the client
				const fakeResponse = fakeCacheResponseMap[message.url];
				this._postMessageBack({ data: { ...message, payload: fakeResponse }, triggeredFrom: triggeredFrom});

			} else if (type === 'sync') {

				this._postMessageBack({data: {url: 'https://wwww.dummyurl.com/_/api/agents_groups'}, triggeredFrom: triggeredFrom});

			}

			// Custom callback added to inspect the msg received inside sw.
			_options.postCallback?.(message);
		};

		// Fake method that post message data back to client after successful fake-caching
		// Simulates 'POST_MSG_TO_ALL_CLIENTS' method and the MessageEvent from the actual SW add-on
		_postMessageBack = (msg) => {
			navigator.serviceWorker.dispatchEvent(new MessageEvent('message', {data : msg}));
		};
	}

	const init = () => {
		window.navigator.serviceWorker = new MockServiceWorkerContainer();
		
		/* eslint-disable no-console */
		console.log('navigator.serviceWorker stub ready for tests!');
	};

	init();
};

export { stubServiceWorker };
