import Response from 'ember-cli-mirage/response';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { FeedbackFeatureType } from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';
import { module, test } from 'qunit';

let service = null;

const STS_ID_1 = 1;
const STS_ID_2 = 2;
const PARENT_ID = 3;
const FEEDBACKS = [
	{ context_id: STS_ID_1, parent_context_id: PARENT_ID, sentiment: 'positive' },
	{ context_id: STS_ID_2, parent_context_id: PARENT_ID, sentiment: 'negative' }
];
const MAPPED_FEEDBACKS = [
	{ entityId: STS_ID_1, parentEntityId: PARENT_ID, sentiment: 'positive' },
	{ entityId: STS_ID_2, parentEntityId: PARENT_ID, sentiment: 'negative' }
];
const SUBMIT_REQUEST = {
	method: 'POST',
	body: {
		sentiment: 'negative',
		feature_type: 0,
		metadata: { context_id: STS_ID_1, parent_context_id: PARENT_ID }
	}
};
const ERROR = { message: 'Error' };

module('Unit | Service | freddy-feedback', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		service = this.owner.lookup('service:freddy/freddy-feedback');
	});

	test('fetchFeedbacksForIds should update feedbacks correctly on success', async function (assert) {
		assert.expect(1);

		this.server.get('/api/_/feedback', () => new Response(200, {}, FEEDBACKS));
		await service.fetchFeedbacksForIds([STS_ID_1, STS_ID_2], PARENT_ID);

		assert.deepEqual(service.feedbacks, MAPPED_FEEDBACKS, 'Feedbacks updated');
	});

	test('fetchFeedbacksForIds should handles errors', async function (assert) {
		assert.expect(1);

		this.sinon = getSinonContext();
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.flashMessages.danger = this.sinon.spy();
		service = this.owner.lookup('service:freddy/freddy-feedback');
		this.server.get('/api/_/feedback', () => new Response(500, {}, ERROR));
		await service.fetchFeedbacksForIds([STS_ID_1, STS_ID_2], PARENT_ID);

		assert.ok(this.flashMessages.danger.calledOnce, 'Error toast called');
	});

	test('Should submit feedback and call onSuccess', async function (assert) {
		assert.expect(2);

		this.sinon = getSinonContext();
		const service = this.owner.lookup('service:freddy/freddy-feedback');
		const fetchStub = this.sinon.stub(service.fetch, 'request').resolves();
		const onSuccessSpy = this.sinon.spy();

		const metadata = {
			context_id: STS_ID_1,
			parent_context_id: PARENT_ID
		};

		await service.submitFeedback({
			featureType: FeedbackFeatureType.STS,
			sentiment: 'negative',
			metadata,
			onSuccess: onSuccessSpy
		});

		assert.ok(
			fetchStub.calledOnceWith('/api/_/feedback', SUBMIT_REQUEST, true),
			'submit request made with expected params'
		);
		assert.ok(onSuccessSpy.calledOnce, 'onSuccess is called');
	});

	test('Should add positive feedback to list', function (assert) {
		const service = this.owner.lookup('service:freddy/freddy-feedback');
		service.vote(STS_ID_1, PARENT_ID, 'positive');

		assert.deepEqual(
			service.feedbacks,
			[MAPPED_FEEDBACKS[0]],
			'Upvoted entity mapped'
		);
	});

	test('Should add negative feedback to list', function (assert) {
		const service = this.owner.lookup('service:freddy/freddy-feedback');
		service.vote(STS_ID_2, PARENT_ID, 'negative');

		assert.deepEqual(
			service.feedbacks,
			[MAPPED_FEEDBACKS[1]],
			'Downvoted entity mapped'
		);
	});

	test('Should track downvote in vote method and call onSuccess', async function (assert) {
		assert.expect(4);

		this.sinon = getSinonContext();
		const service = this.owner.lookup('service:freddy/freddy-feedback');
		const fetchStub = this.sinon.stub(service.fetch, 'request').resolves();
		const onSuccessSpy = this.sinon.spy();

		await service.vote(STS_ID_1, PARENT_ID, 'negative', onSuccessSpy);

		assert.ok(
			fetchStub.calledOnce,
			'API call was made'
		);
		assert.ok(onSuccessSpy.calledOnce, 'onSuccess callback was called');
		assert.deepEqual(
			service.lastDownvotedEntityId,
			STS_ID_1,
			'Last downvote id updated'
		);
		assert.equal(
			service.downvotedTicketList.length,
			1,
			'Downvoted ticket list updated'
		);
	});

	test('fetchFeedback should return feedback correctly on success', async function (assert) {
		assert.expect(2);

		this.server.get('/api/_/feedback', (schema, request) => {
			const { queryParams } = request;
			assert.deepEqual(
				{
					feature_type: '1',
					context_id: `${STS_ID_1},${STS_ID_2}`,
					parent_context_id: PARENT_ID.toString(),
					user_id: '123'
				},
				queryParams,
				'Query parameters are correctly formatted'
			);

			return new Response(200, {}, FEEDBACKS);
		});

		const result = await service.fetchFeedback({
			featureType: 1,
			contextIds: [STS_ID_1, STS_ID_2],
			parentContextId: PARENT_ID,
			userId: 123
		});

		assert.deepEqual(result, FEEDBACKS, 'Returns feedback correctly');
	});

	test('fetchFeedback should handle errors and show flash message', async function (assert) {
		assert.expect(1);

		this.sinon = getSinonContext();
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.flashMessages.danger = this.sinon.spy();
		service = this.owner.lookup('service:freddy/freddy-feedback');

		this.server.get('/api/_/feedback', () => new Response(500, {}, ERROR));

		await service.fetchFeedback({
			featureType: 1,
			contextIds: [STS_ID_1, STS_ID_2],
			parentContextId: PARENT_ID,
			userId: 123
		});

		assert.ok(this.flashMessages.danger.calledOnce, 'Error flash message was called');
	});

	test('setFeedbackValues should set moduleId and moduleName', function (assert) {
		assert.expect(4);

		const service = this.owner.lookup('service:freddy/freddy-feedback');
		const testId = 'test-id-123';
		const testType = FeedbackFeatureType.RESOLUTION_GENERATOR;
		const testModuleId = 456;
		const testModuleName = 'Ticket';

		service.setFeedbackValues(testId, testType, testModuleId, testModuleName);

		assert.equal(service.generatedTextId, testId, 'generatedTextId is set correctly');
		assert.equal(service.featureType, testType, 'featureType is set correctly');
		assert.equal(service.moduleId, testModuleId, 'moduleId is set correctly');
		assert.equal(service.moduleName, testModuleName, 'moduleName is set correctly');
	});

	test('setFeedbackValues should handle null moduleId and moduleName', function (assert) {
		assert.expect(4);

		const service = this.owner.lookup('service:freddy/freddy-feedback');
		const testId = 'test-id-123';
		const testType = FeedbackFeatureType.RESOLUTION_GENERATOR;

		service.setFeedbackValues(testId, testType, null, null);

		assert.equal(service.generatedTextId, testId, 'generatedTextId is set correctly');
		assert.equal(service.featureType, testType, 'featureType is set correctly');
		assert.equal(service.moduleId, null, 'moduleId is set to null');
		assert.equal(service.moduleName, null, 'moduleName is set to null');
	});

	test('clearFeedbackValues should reset moduleId and moduleName', function (assert) {
		assert.expect(4);

		const service = this.owner.lookup('service:freddy/freddy-feedback');
		service.setFeedbackValues('test-id', FeedbackFeatureType.RESOLUTION_GENERATOR, 123, 'Ticket');

		service.clearFeedbackValues();

		assert.equal(service.generatedTextId, null, 'generatedTextId is reset');
		assert.equal(service.featureType, null, 'featureType is reset');
		assert.equal(service.moduleId, null, 'moduleId is reset');
		assert.equal(service.moduleName, null, 'moduleName is reset');
	});

	test('moduleId and moduleName should be null initially', function (assert) {
		assert.expect(2);

		const service = this.owner.lookup('service:freddy/freddy-feedback');

		// Access the properties to ensure they're covered
		assert.equal(service.moduleId, null, 'moduleId is null initially');
		assert.equal(service.moduleName, null, 'moduleName is null initially');
	});
});
