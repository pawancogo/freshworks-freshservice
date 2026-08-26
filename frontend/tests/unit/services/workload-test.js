import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';
import { resolve } from 'rsvp';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from "freshservice/tests/lib/intl";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

const checkWorkspaceInQueryHash = (queryHash) => {
	return queryHash.filter(hash => hash.condition === 'workspace_id');
}
const MOCK_FETCH_SERVICE = Service.extend({
	request(path, options) {
		let response = null;
		this.setProperties({
			path,
			options
		});
		if(path === 'workload/users/123/assignment_metrics') {
			response = {
				total: 10,
				unplanned: 0,
				overdue: 2
			};
		}else if(path.indexOf('freshrelease/settings/filter_issues') > -1) {
			response = {
				body: {
					issues: [],
					meta: {
						totalPage: 12
					}
				}
			}
		} else {
			response = {
				data: [],
				tickets: [],
				has_next: false
			}
		}

		return resolve(response);
	}
})

module('Unit | Service | workload', function(hooks) {
	setupSinonSandbox(hooks);
  setupTest(hooks);
	setupTranslations(hooks, {
		fs: {
			workload: {
				gantt: {
					reassign_failure: "{entity} cannot be assigned to {userName}"
				}
			}
		}
	})

	hooks.beforeEach(function() {
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		this.set('infinityModelOptions', {
			page: 1,
			per_page: 30,
			planType: 'planned',
			statusType: 'overdue',
			sortOrder: 'asc',
			sortBy: 'planned_start_date',
			queryHash: [],
			userId: '123'
		});
	});

	test('it exists', function(assert) {
    let service = this.owner.lookup('service:workload');
    assert.ok(service);
  });

	test('it should make request to fetch assignment metrics', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
    service.getAssignmentsMetrics('123');
		assert.equal(fetchService.path, 'workload/users/123/assignment-metrics?entity_type=');
		assert.equal(fetchService.options.method, 'GET');
  });

	test('it should make request to fetch assignments of change type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
		service.updateSliderItemsList(['change']);
    service.fetchAssignments('change', this.infinityModelOptions);
		assert.equal(fetchService.path, 'changes/filtered_index');
		assert.equal(fetchService.options.method, 'POST');
  });

	test('it should make request to fetch assignments of problem type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
		service.updateSliderItemsList(['problem']);
    service.fetchAssignments('problem', this.infinityModelOptions);
		assert.equal(fetchService.path, 'problems/filtered_index');
		assert.equal(fetchService.options.method, 'POST');
  });

	test('it should make request to fetch assignments of release type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
		service.updateSliderItemsList(['release']);
    service.fetchAssignments('release', this.infinityModelOptions);
		assert.equal(fetchService.path, 'releases/filtered_index');
		assert.equal(fetchService.options.method, 'POST');
  });

	test('it should make request to fetch assignments of task type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
		service.updateSliderItemsList(['task']);
    service.fetchAssignments('task', this.infinityModelOptions);
		assert.equal(fetchService.path, 'tasks/filtered-index');
		assert.equal(fetchService.options.method, 'POST');
  });

	test('it should make request to fetch assignments of ticket type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
		service.updateSliderItemsList(['ticket']);
    service.fetchAssignments('ticket', this.infinityModelOptions);
		assert.ok(fetchService.path.indexOf('tickets') > -1);
		assert.equal(fetchService.options.method, 'GET');
  });

	test('it should make request to fetch assignments of project tasks type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let fetchService = this.owner.lookup('service:fetch');
		service.updateSliderItemsList(['project_task']);
    service.fetchAssignments('project_task', this.infinityModelOptions);
		assert.ok(fetchService.path.indexOf('freshrelease/settings/filter_issues') > -1 );
		assert.equal(fetchService.options.method, 'GET');
  });

	test('it should validate workspace removal for task type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let infinityModelOptions = {
			"per_page": 30,
			"page": 1,
			"sortBy": "created_at",
			"shouldSort": true,
			"sortOrder": "asc",
			"planType": "all",
			"statusType": "all",
			"statusId": "all",
			"userId": "12152",
			"queryHash": [{"value": ["true", "false"], "condition": "planned", "type": "default", "operator": "is_in"}, {"value": "task", "condition": "work_type", "type": "default", "operator": "is_in"}, {"value": "1", "condition": "workspace_id", "operator": "is", "type": "default"}]
		}
		service.updateSliderItemsList(['project_task']);
		service._makePCRLists('task', infinityModelOptions);
    assert.equal(checkWorkspaceInQueryHash(infinityModelOptions.queryHash).length, 0, 'Workspace removed for task module');
  });

	test('it should validate workspace removal for problem type', function(assert) {
    let service = this.owner.lookup('service:workload');
		let infinityModelOptions = {
			"per_page": 30,
			"page": 1,
			"sortBy": "created_at",
			"shouldSort": true,
			"sortOrder": "asc",
			"planType": "all",
			"statusType": "all",
			"statusId": "all",
			"userId": "12152",
			"queryHash": [{"value": ["true", "false"], "condition": "planned", "type": "default", "operator": "is_in"}, {"value": "ticket", "condition": "work_type", "type": "default", "operator": "is_in"}, {"value": "1", "condition": "workspace_id", "operator": "is", "type": "default"}]
		}
		service.updateSliderItemsList(['project_task']);
		service._makePCRLists('problem', infinityModelOptions);
    assert.equal(checkWorkspaceInQueryHash(infinityModelOptions.queryHash).length, 1, 'Workspace is present in query hash for problem module');
  });

	test('it should show error flash for reassignment task failure', function(assert) {
		String.prototype.fs_capitalize = function() { return this.toString() }; //actual function definition is not required for this test
		const username = 'Jack', module = 'task';
		let errorFlash = spyFlashMessage("danger");
		let service = this.owner.lookup('service:workload');
		service.showReassignmentFailureMessage({ type: module }, username);
		assert.ok(errorFlash.calledOnce);
		assert.ok(
			errorFlash.calledOnceWithExactly(`${this.intl.t('fs.modules.task')} cannot be assigned to ${username}`),
			"Expected failure toastr message was shown"
		);
		delete String.prototype.fs_capitalize;
	});
});
