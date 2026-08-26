import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { module, test } from 'qunit';

module('Unit | Service | metrics/tfs', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	let service;

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		service = this.owner.lookup('service:metrics.tfs');
	});

	test('trackTfsAcceptanceMetrics should track all accepted fields when conditions are met', function (assert) {
		assert.expect(10);

		stubCurrentAccount();

		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const getTicketMetricsPayloadSpy = this.sinon.stub(freddyAddonsService, 'getTicketMetricsPayload').callsFake((moduleId, feature, metricType) => {
			return {
				module_name: 'Ticket',
				module_id: moduleId,
				feature_name: feature,
				event_type: 'click',
				metric_type: metricType
			};
		});
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		const modelSchema = {
			displayId: '123',
			groupId: '1', // camelized from group_id
			category: 'Hardware',
			priority: '2',
			impact: '2',
			urgency: '2'
		};

		const suggestedFields = {
			group_id: '1',
			category: 'Hardware',
			priority: '2',
			impact: '2',
			urgency: '2'
		};

		service.trackTfsAcceptanceMetrics(modelSchema, suggestedFields, true, 'ticket');

		// Verify that metrics were called for all 5 fields (covers lines 30, 32, 33, 34, 35, 40)
		assert.equal(performSpy.callCount, 5, 'Metrics API was called 5 times for all accepted fields');
		assert.ok(getTicketMetricsPayloadSpy.called, 'getTicketMetricsPayload was called');
		assert.equal(getTicketMetricsPayloadSpy.callCount, 5, 'getTicketMetricsPayload was called 5 times');
		// Verify all calls used correct displayId and feature name
		const allCallsCorrect = getTicketMetricsPayloadSpy.getCalls().every(call => 
			call.args[0] === '123' && call.args[1] === 'ticket_field_suggester'
		);
		assert.ok(allCallsCorrect, 'getTicketMetricsPayload was always called with correct displayId and feature name');
		
		// Verify group_id uses 'group' as metric type
		const groupCall = performSpy.getCalls().find(call => 
			call.args[0]?.payload?.metric_type === 'group_accepted'
		);
		assert.ok(groupCall, 'Found group_accepted metric call for group_id field');

		// Verify other fields use their own names
		const categoryCall = performSpy.getCalls().find(call => 
			call.args[0]?.payload?.metric_type === 'category_accepted'
		);
		assert.ok(categoryCall, 'Found category_accepted metric call');

		const priorityCall = performSpy.getCalls().find(call => 
			call.args[0]?.payload?.metric_type === 'priority_accepted'
		);
		assert.ok(priorityCall, 'Found priority_accepted metric call');

		const impactCall = performSpy.getCalls().find(call => 
			call.args[0]?.payload?.metric_type === 'impact_accepted'
		);
		assert.ok(impactCall, 'Found impact_accepted metric call');

		const urgencyCall = performSpy.getCalls().find(call => 
			call.args[0]?.payload?.metric_type === 'urgency_accepted'
		);
		assert.ok(urgencyCall, 'Found urgency_accepted metric call');

		// Verify the path is correct
		assert.equal(performSpy.firstCall.args[0].path, '/ticket_field_suggester/click', 'Correct API path is used');
	});

	test('trackTfsAcceptanceMetrics should not track when module is not ticket', function (assert) {
		assert.expect(1);

		stubCurrentAccount();

		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		service.trackTfsAcceptanceMetrics({}, {}, true, 'problem');

		assert.equal(performSpy.callCount, 0, 'Metrics API was not called for non-ticket module');
	});

	test('trackTfsAcceptanceMetrics should not track when showFieldsSuggestion is false', function (assert) {
		assert.expect(1);

		stubCurrentAccount();

		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		service.trackTfsAcceptanceMetrics({}, { priority: '2' }, false, 'ticket');

		assert.equal(performSpy.callCount, 0, 'Metrics API was not called when showFieldsSuggestion is false');
	});

	test('trackTfsAcceptanceMetrics should not track when suggestedFields is empty', function (assert) {
		assert.expect(1);

		stubCurrentAccount();

		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		service.trackTfsAcceptanceMetrics({}, {}, true, 'ticket');

		assert.equal(performSpy.callCount, 0, 'Metrics API was not called when suggestedFields is empty');
	});

	test('trackTfsAcceptanceMetrics should only track fields that are accepted as-is', function (assert) {
		assert.expect(2);

		stubCurrentAccount();

		const freddyAddonsService = this.owner.lookup('service:freddy/addon');
		const performSpy = this.sinon.spy(freddyAddonsService.logMetricsApi, 'perform');

		const modelSchema = {
			displayId: '123',
			priority: '2',
			category: 'Software' // Different from suggested
		};

		const suggestedFields = {
			priority: '2', // Accepted
			category: 'Hardware' // Not accepted (different value)
		};

		service.trackTfsAcceptanceMetrics(modelSchema, suggestedFields, true, 'ticket');

		// Only priority should be tracked (accepted), category should not (not accepted)
		assert.equal(performSpy.callCount, 1, 'Metrics API was called only for accepted field');
		assert.equal(performSpy.firstCall.args[0].payload.metric_type, 'priority_accepted', 'Correct metric type for accepted field');
	});
});
