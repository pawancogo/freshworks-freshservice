import WorkloadAssignment from 'freshservice/Class/WorkloadAssignment';
import { transformToWorkloadAssignment, resolveResponseWithArrayProxy } from 'freshservice/utils/workload';
import { module, test } from 'qunit';

module('Unit | Utility | workload', function () {

	test('should transform the array of type WorkloadAssignment', function (assert) {
		let response = [{
			'id': '1',
			'subject': 'Test item 1',
			'start_date': '22-05-2022',
			'due_by': '27-05-2022',
			'key': 'TEST-1',
			'planned_effort': '2h',
		}];
		let mappingKeys = {
			'title': 'subject',
			'plannedStartDate': 'start_date',
			'plannedEndDate': 'end_date',
			'humanDisplayId': 'key'
		}
		let result = transformToWorkloadAssignment(response, 'test', mappingKeys);
		assert.ok(result);
		assert.true(result[0] instanceof WorkloadAssignment, 'should be the instance of WorkloadAssignment');
		assert.equal(result[0].title, response[0].subject, 'should be subject with mapping keys');
		assert.equal(result[0].id, `1`, 'id should be 1');
		assert.equal(result[0].humanDisplayId, response[0].key, 'humanDisplayId should be as TEST-1');
	});

	test('should convert to array proxy for the response', function (assert) {
		let response = {
			datas: [{
				'id': '1',
				'subject': 'Test item 1',
				'start_date': '22-05-2022',
				'due_by': '27-05-2022',
				'key': 'TEST-1',
				'planned_effort': '2h',
			}],
			offset: 12,
			has_next: true
		};
		let arrayProxy = resolveResponseWithArrayProxy(response, 'datas');
		assert.ok(arrayProxy);
		assert.equal(arrayProxy.meta.has_next, true);
		assert.equal(arrayProxy.meta.offset, 12);
		assert.equal(arrayProxy.length, 1);
	});
});
