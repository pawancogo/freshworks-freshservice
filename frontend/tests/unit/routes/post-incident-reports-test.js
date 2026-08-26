import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import {
	TABLE_CONFIG, DEFAULT_QUERY_HASH
} from 'freshservice/constants/post-incident-reports/list';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const testCurrentAccount = {
	features: ['major_incident']
};

const testCurrentUser = {
	userData: {
		privileged_workspaces: { manage_tickets: [2, 3] }
	}
};

module('Unit | Route | post-incident-reports', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		stubCurrentAccount(testCurrentAccount);
		stubCurrentUser(testCurrentUser);
		this.store = this.owner.lookup('service:store');
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentUser = this.owner.lookup('service:current-user');
		this.route = this.owner.lookup('route:post-incident-reports');
	});

	test('check before Model not abort scenario', async function (assert) {
		const transitionToSpy = sinon.spy();

		let workspaces = this.owner.lookup('service:workspaces');
		workspaces.getCurrentUserWorkspaces = () => {
			return [
				{
					id: 2,
					templateType: 'it'
				},
				{
					id: 3,
					templateType: 'it'
				}
			];
		}

		let isAbortCalled = false;
		const transition = {
			abort: () => {
				isAbortCalled = true;
			}
		};
		sinon.stub(this.route, 'transitionTo').value(transitionToSpy);
		await this.route.beforeModel(transition);
		assert.false(isAbortCalled, 'Route is not aborted when required priveleges and features are present');
	});

	test('check before Model abort scenario', async function (assert) {
		const transitionToSpy = sinon.spy();

		let workspaces = this.owner.lookup('service:workspaces');
		workspaces.getCurrentUserWorkspaces = () => {
			return [];
		}

		let isAbortCalled = false;
		const transition = {
			abort: () => {
				isAbortCalled = true;
			}
		};
		sinon.stub(this.route, 'transitionTo').value(transitionToSpy);
		await this.route.beforeModel(transition);
		assert.true(isAbortCalled, 'Route is aborted when because user does not have manage privileges in any workspaces');
	});

	test('check Model scenario', async function (assert) {
		this.route.postIncidentReportsService = {
			pageParamsPref: {
				page: 1,
				per_page: 30,
				order_by: 'created_at',
				order_type: 'desc',
				query_hash: []
			},
		};
		let params = {
			page: 1,
			order_type: 'asc',
			query_hash: DEFAULT_QUERY_HASH,
		};
		let pirModel = this.route.model(params);

		// Assert that the model's params match the expected values
		assert.equal(
			pirModel.modelParams.page,
			this.route.postIncidentReportsService.pageParamsPref.page,
			'Model is called in the route and model params are passed'
		);
		assert.equal(
			pirModel.selectedView.queryHash,
			DEFAULT_QUERY_HASH,
			'Query hash set correctly'
		);
		const consoleErrorStub = sinon.stub(console, 'error');
		params = {
			query_hash: 'invalid_json',
		};
		pirModel = this.route.model(params);
		assert.ok(
			consoleErrorStub.calledWith('Failed to parse queryHash:'),
			'Error message logged'
		);
		consoleErrorStub.restore();
	});

	test('createFinalParams - combines parameters correctly', function (assert) {
		this.route.postIncidentReportsService.pageParamsPref = {
			order_by: 'created_at',
			per_page: 30,
		};
		const params = {
			page: 1,
			order_type: 'asc',
		};

		const finalParams = this.route.createFinalParams(params);
		assert.deepEqual(
			finalParams,
			{
				...TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES,
				order_by: 'created_at',
				per_page: 30,
				page: 1,
				order_type: 'asc',
			},
			'Parameters combined correctly'
		);
	});
});
