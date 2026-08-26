import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';
import { run } from '@ember/runloop';
import faker from 'faker';
import sinon from 'sinon';
import FreddyTranslationPayloadHandler from 'freshservice/Class/freddy/ai-translation/payload-handler';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_ID = 'test-translate-id';

class MockSocketService extends Service {
	getTracerIndex() {
		return 0;
	}
}

module('Unit | Class | Freddy Translate | Payload Handler', function (hooks) {
	setupTest(hooks);

	function createContent(length = 5) {
		return Array.from({ length }, () => faker.lorem.sentence(10));
	}

	hooks.beforeEach(async function () {
		this.set('handler', new FreddyTranslationPayloadHandler({ currentUserLang: 'en', log: console.log }));
	});

	hooks.afterEach(async function () {
		this.handler.destroyReferences();
		this.set('handler', null);
	});

	test('Should construct the payload as expected', function (assert) {
		const content = createContent();
		const id = faker.random.uuid();
		const callback = () => {};

		this.handler.addPayload({ content, id, callback });

		assert.equal(this.handler.payload.length, 1, 'Should have 1 payload');
		assert.equal(this.handler.payload[0].messagePayload.texts.length, 5, 'Should have 5 segments (one per content item, preserves boundaries)');
		assert.equal(this.handler.payload[0].messagePayload.ref.id, id, 'Should have the same id');
		assert.equal(this.handler.payload[0].messagePayload.ref.part, 0, 'Should have the part set to 0');
		assert.equal(this.handler.payload[0].messagePayload.to, 'en', 'Should have the to set to en');
	});

	test('Should split the payload when exceeded the max limit', function (assert) {
		const content = createContent(1500);
		const id = faker.random.uuid();
		const callback = () => {};

		this.handler.addPayload({ content, id, callback });

		assert.equal(this.handler.payload.length, 2, 'Should have 2 payloads');
		// Each payload has segments as array (first chunk 1000, second 500)
		assert.equal(this.handler.payload[0].messagePayload.texts.length, 1000, 'Should have 1000 segments in first chunk');
		assert.equal(this.handler.payload[1].messagePayload.texts.length, 500, 'Should have 500 segments in second chunk');
		assert.equal(this.handler.payload[0].messagePayload.ref.id, id, 'Should have the same id');
		assert.equal(this.handler.payload[1].messagePayload.ref.id, id, 'Should have the same id');
		assert.equal(this.handler.payload[0].messagePayload.ref.part, 0, 'Should have the part set to 0');
		assert.equal(this.handler.payload[1].messagePayload.ref.part, 1, 'Should have the part set to 1');
	});

	// Should callback when data is received even in different parts and different order
	test('Should callback with proper response when API response is received in any order', function (assert) {
		const componentContext = {
			firstCallback: () => {},
			secondCallback: () => {}
		}
		const firstContent = createContent(1500);
		const firstId = faker.random.uuid();
		const firstCallback = sinon.spy(componentContext, 'firstCallback');

		const secondContent = createContent(100);
		const secondId = faker.random.uuid();
		const secondCallback = sinon.spy(componentContext, 'secondCallback');

		const createResponse = (content) => content.map(text => `${text} - Translated`);

		const respond = (response) => {
			this.handler.processResponse(response);
			this.handler.respondToComponents();
		}

		let responseFirstContent = [...firstContent];
		let expectFirstContent = createResponse([...firstContent]);
		let expectSecondContent = createResponse([...secondContent]);

		const responseOne = [{
			ref: { id: firstId, part: 0 },
			translated_text: createResponse(responseFirstContent.splice(0,1000))
		}];

		const responseTwo = [{
			ref: { id: firstId, part: 1 },
			translated_text: createResponse(responseFirstContent.splice(0, 1000))
		}];

		const responseThree = [{
			ref: { id: secondId, part: 0 },
			translated_text: expectSecondContent
		}];

		this.handler.addPayload({ content: firstContent, id: firstId, callback: componentContext.firstCallback });
		this.handler.addPayload({ content: secondContent, id: secondId, callback: componentContext.secondCallback });

		assert.equal(this.handler.payload.length, 3, 'Should have 3 payloads');

		this.handler.updateOnAwaiting();
		respond(responseThree);
		respond(responseTwo);
		respond(responseOne);

		assert.ok(firstCallback.calledWith(expectFirstContent), 'Should call the first callback with expected response');
		assert.ok(secondCallback.calledWith(expectSecondContent), 'Should call the second callback with expected response');
	});

	// Should callback as empty array when there is error in the response
	test('Should callback as empty array when there is error in the response', function (assert) {
		const componentContext = { callback: () => {} };
		const content = createContent();
		const id = faker.random.uuid();
		const callback = sinon.spy(componentContext, 'callback');

		const response = [{
			ref     : { id: id, part: 0 },
			code    : 'VALIDATION_FAILED',
      message : 'Texts exceeded max length'
		}];

		this.handler.addPayload({ content, id, callback: componentContext.callback });

		assert.equal(this.handler.payload.length, 1, 'Should have 1 payload');

		this.handler.updateOnAwaiting();
		this.handler.processResponse(response);
		this.handler.respondToComponents();

		assert.ok(callback.calledWith([]), 'Should call the callback with empty array response');
	});

	// Should callback as empty array when there is error in the response
	test('Should callback with two empty arrays on timeout', function (assert) {
		const componentContext = { callback: () => {} };
		const content = createContent();
		const id = faker.random.uuid();
		const callback = sinon.spy(componentContext, 'callback');

		this.handler.addPayload({ content, id, callback: componentContext.callback });

		assert.equal(this.handler.payload.length, 1, 'Should have 1 payload');

		this.handler._respondTimeout(id);

		assert.ok(callback.calledWith([],[]), 'Should call the callback with 2 empty array response');
	});

	module('TranslationService | onTranslationReceived', function (serviceHooks) {
		serviceHooks.beforeEach(function () {
			this.owner.register('service:sockets.freddy-translation-rts', MockSocketService);
			stubCurrentAccount({
				isFreddyCopilotEnabled: true,
				hasFreddyConfig: () => true,
				id: 1
			});
			stubCurrentUser({
				userId: 1,
				language: 'en',
				isRtl: false
			});
		});

		test('uses array of segments when API returns multiple strings (full-page translate)', function (assert) {
			assert.expect(2);

			const service = this.owner.lookup('service:freddy.translations');
			const callbackSpy = sinon.spy();

			service.translationPH.addPayload({
				content: ['Segment one', 'Segment two'],
				id: TEST_ID,
				callback: callbackSpy
			});
			service.translationPH.updateOnAwaiting();

			const response = {
				messages: [
					{
						ref: { id: TEST_ID, part: 0 },
						translated_text: ['Translated one', 'Translated two']
					}
				]
			};

			run(() => {
				service.onTranslationReceived(response);
			});

			assert.ok(callbackSpy.calledOnce, 'Callback is invoked once');
			assert.deepEqual(
				callbackSpy.firstCall.args[0],
				['Translated one', 'Translated two'],
				'Callback receives array of segments when API returns multiple strings'
			);
		});

		test('normalizes multiple messages (e.g. full-page translate)', function (assert) {
			assert.expect(2);

			const service = this.owner.lookup('service:freddy.translations');
			const callback1 = sinon.spy();
			const callback2 = sinon.spy();

			service.translationPH.addPayload({ content: ['A'], id: 'id-1', callback: callback1 });
			service.translationPH.addPayload({ content: ['B', 'C'], id: 'id-2', callback: callback2 });
			service.translationPH.updateOnAwaiting();

			const response = {
				messages: [
					{ ref: { id: 'id-1', part: 0 }, translated_text: ['X<sep>Y'] },
					{ ref: { id: 'id-2', part: 0 }, translated_text: ['Trans B', 'Trans C'] }
				]
			};

			run(() => {
				service.onTranslationReceived(response);
			});

			assert.deepEqual(callback1.firstCall.args[0], ['X', 'Y'], 'First message split by delimiter');
			assert.deepEqual(callback2.firstCall.args[0], ['Trans B', 'Trans C'], 'Second message uses array as-is');
		});
	});
});
