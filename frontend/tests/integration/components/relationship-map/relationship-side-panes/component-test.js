import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { capitalize } from '@ember/string';

// setup inclusion
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import map from 'freshservice/tests/pages/components/relationship-map';
import TimeUtil from "freshservice/utils/time-util";
import sinon from 'sinon';

const JOB_ID = 'b5c94fd5-56a2-4ec2-8942-8a67cab380cc';
const NODE_TYPE = 'Consumable';
const DATE_FORMAT = 'ddd, D MMM YYYY h:mm A';
const NODE = {
	id: 858,
	asset_type_id: 4,
	type: 'asset',
	name: 'Logitech Mouse',
	asset_type_name: 'Consumable',
	asset_type_ref_id: 125000000000000,
};

const REQUESTER_NODE = {
	id: 1,
	name: "Jack",
	type: "requester"
};

const DEPARTMENT_NODE ={
	id: 1,
	name: "Development",
	type: "department"
};

module('Integration | Component | relationship-map | relationship-side-panes', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(async function () {
		this.server.createList('relationship-type', 10);
		this.server.createList('asset-type', 30);
		this.server.createList('relationship-map-node', 10);
	});

	test('Add relationship side pane should trigger the save call and reload the map on submit', async function(assert) {

		let reloadRelationshipMapSpy = sinon.spy(),
		clearMapSpy = sinon.spy(),
		successFlashSpy = spyFlashMessage(),
		mockRequest = sinon.spy(() => {
			return {
				job_id: JOB_ID
			};
		}),
		expectedRequestBody = {
			relationships: [{
				relationship_type: {
					id: '1',
					stream: 'down'
				},
				node_type: 'asset',
				node_id: 0
			}]
		};
		this.server.post('/api/_/assets/:id/relationships', (schema, request) => mockRequest(JSON.parse(request.requestBody)), 201);

		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			clearMap: clearMapSpy,
			reloadRelationshipMap: reloadRelationshipMapSpy,
		});

		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		await map.assetsList[0].selectRow();
		await map.formUtils.selectSingle('relationship-type-wrapper', 1);
		await map.addRelationship();

		assert.ok(await clearMapSpy.calledOnce, 'Existing map cleared');
		assert.ok(await mockRequest.calledOnceWithMatch(expectedRequestBody), 'API successfully triggered')
		assert.ok(await successFlashSpy.calledOnce, 'Success message shown');
		assert.ok(await reloadRelationshipMapSpy.calledOnce, 'Map reloaded with new data');
	});

	test('Add relationship side pane should throw error message and reload  on submit in case of api errors', async function(assert) {

		let errorFlashSpy = spyFlashMessage('danger'),
			reloadRelationshipMapSpy = sinon.spy();

		this.server.get(`/api/_/jobs/${JOB_ID}`, () => {
			return {
				relationships: [{
					success: false
				}]
			}
		}, 500);

		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: reloadRelationshipMapSpy,
			clearMap: () => {},
		});

		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		await map.assetsList[0].selectRow();
		await map.formUtils.selectSingle('relationship-type-wrapper', 1);
		await map.addRelationship();

		assert.ok(await errorFlashSpy.calledOnce, 'Error message thrown');
		assert.ok(await reloadRelationshipMapSpy.calledOnce, 'Map reloaded with new data');
	});

	test('Changing relationship type should reload the node list with selected node type', async function(assert) {
		let relationshipMapNodes = this.server.db.relationshipMapNodes,
			mockRequest = sinon.fake.returns({
				nodes: relationshipMapNodes,
				meta: {
					count: relationshipMapNodes.length
				}
			}),
			expectedRequestBody = {
				ci_type_id: '1',
				page: '1',
				per_page: '20',
				option: 'assets'
			};
		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: () => {},
			clearMap: () => {},
		});
		this.server.get('/api/_/nodes/:module/:node_id', (schema, request) => mockRequest(request.queryParams, schema), 200);
		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);
		await map.formUtils.selectSingleByClassName('.select-entityType', 0);
		await map.formUtils.selectSingleByClassName('.select-sub-entityType', 1);
		assert.ok(await mockRequest.calledWithMatch(expectedRequestBody), 'API triggered with proper node type')
	});
	test('Pagination in the node list table should work as expected', async function(assert) {
		let relationshipMapNodes = this.server.db.relationshipMapNodes,
			mockRequest = sinon.fake.returns({
				nodes: relationshipMapNodes,
				meta: {
					count: 30
				}
			});
		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: () => {},
			clearMap: () => {},
		});
		this.server.get('/api/_/nodes/:module/:node_id', (schema, request) => mockRequest(request.queryParams, schema), 200);
		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);
		await map.navigateToNextPage();
		await map.navigateToPrevPage();
		assert.equal(mockRequest.firstCall.args[0].page, '1', 'Side pane loaded in first page');
		assert.equal(mockRequest.secondCall.args[0].page, '2', 'Navigated to second page');
		assert.equal(mockRequest.thirdCall.args[0].page, '1', 'Returned back to first page');
	});

	test('Relationship type search should work as expected', async function(assert) {
		let searchTerm = this.server.db.relationshipTypes[0].downstream_relation;

		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: () => {},
			clearMap: () => {},
		});

		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		await map.assetsList[0].selectRow();
		await map.searchRelationshipType(searchTerm);

		assert.equal(map.relationshipDropdownOptions[0].name, searchTerm, 'Search result populated');
	});

	test('Clicking on Department node should load deparment details', async function(assert) {
		this.server.loadFixtures('relationshipDeptDetails');

		this.setProperties({
			hoveredNodeData: DEPARTMENT_NODE,
			hoveredNodeType: DEPARTMENT_NODE.type,
			navigateToModule:  () => {},
			clearMap: () => {},
		});
		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{false}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@navigateToModule = {{this.navigateToModule}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);
		await assert.equal(map.departmentHeadValue, capitalize(this.server.db.relationshipDeptDetails[0].department_head.name), 'Department head is as expected')
		await assert.equal(map.primeUserValue, capitalize(this.server.db.relationshipDeptDetails[0].prime_user.name), 'Prime user is as expected')
	});

	test('Clicking on Asset node should load Asset details', async function(assert) {
		this.server.loadFixtures('relationshipAssetDetails');
		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			navigateToModule:  () => {},
			clearMap: () => {},
		});
		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{false}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@navigateToModule = {{this.navigateToModule}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		assert.equal(map.assetStateValue,  capitalize(this.server.db.relationshipAssetDetails[0].state_name), 'Asset state is as expected')
		assert.equal(map.usedByValue,  capitalize(this.server.db.relationshipAssetDetails[0].used_by.name), 'Used by is as expected')
		assert.equal(map.managedByValue,  capitalize(this.server.db.relationshipAssetDetails[0].managed_by.name), 'Managed by is as expected')
		assert.equal(map.assetImpactValue, this.server.db.relationshipAssetDetails[0].impact, 'Impact is as expected')


	});

	test('Clicking on Requester node should load Requester details', async function(assert) {
		this.server.loadFixtures('relationshipReqDetails');
		this.setProperties({
			hoveredNodeData: REQUESTER_NODE,
			hoveredNodeType: REQUESTER_NODE.type,
			navigateToModule:  () => {},
			clearMap: () => {},
		});
		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{false}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@navigateToModule 		= {{this.navigateToModule}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		await assert.equal(map.locationNameValue, capitalize(this.server.db.relationshipReqDetails[0].location.name), 'Location is as expected')
		await assert.equal(map.reportingManagerValue, capitalize(this.server.db.relationshipReqDetails[0].reporting_manager.name), 'Reporting manager is as expected')
		await assert.equal(map.userEmailValue, this.server.db.relationshipReqDetails[0].email, 'Email Id  is as expected')
	});

	test('Each tab of unresolved issues should display corresponding details', async function(assert) {
		let firstIssue,
		moment = this.owner.lookup("service:moment");

		this.server.loadFixtures('relationshipAssetDetails');
		this.server.createList('relationship-map-issue', 10);

		firstIssue = this.server.db.relationshipMapIssues[0];

		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			navigateToModule:  () => {},
			clearMap: () => {},
		});

		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{false}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@navigateToModule 		=	{{this.navigateToModule}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		await assert.equal(map.ticketCards[0].issueName, `${firstIssue.subject} #${firstIssue.human_display_id}`, 'Subject displayed as expected in tickets');
		await assert.equal(map.ticketCards[0].userName, firstIssue.requester_name, 'User name dislplayed as expected in tickets');

		await map.selectChangeTab();
		
		await assert.equal(map.changeCards[0].issueName, `${firstIssue.subject} #${firstIssue.human_display_id}`, 'Subject displayed as expected in changes');
		await assert.equal(map.changeCards[0].userName, firstIssue.requester_name, 'User name dislplayed as expected in changes');
		await assert.equal(map.changeCards[0].startDate, TimeUtil.formatDate(firstIssue.planned_start_date, DATE_FORMAT, moment), 'Start date displayed as expected in changes');
		await assert.equal(map.changeCards[0].endDate, TimeUtil.formatDate(firstIssue.planned_end_date, DATE_FORMAT, moment), 'End date dislplayed as expected in changes');
	});

	test('Node type search should work as expected', async function(assert) {
		let searchTerm = this.server.db.relationshipMapNodes[0].name;

		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: () => {},
			clearMap: () => {},
		});

		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);

		await map.searchNode(searchTerm);

		assert.equal(map.assetsList[0].assetName, searchTerm, 'Search result populated');
	});

	test("Should be able to view sub entity type dropdowns for some selected entities", async function(assert) {
		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: () => {},
			clearMap: () => {},
		});
		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);
		await map.formUtils.selectSingle('entityType', 0);
		assert.ok(map.isSubEntityTypeDropdownVisible, "Sub entity dropdown should be visible if entity type is asset");
		await map.formUtils.selectSingle('entityType', 4);
		assert.ok(map.isSubEntityTypeDropdownVisible, "Sub entity dropdown should not be visible if entity type is department");
		await map.formUtils.selectSingle('entityType', 2);
		assert.notOk(map.isSubEntityTypeDropdownVisible, "Sub entity dropdown should be visible if entity type is software");
	});

	test('should be able search software types', async function(assert) {
		const mockRequest = sinon.fake.returns({
			applications: [{
				id: 1,
				name: "Freshservice"
			}]
		}), filterParam = '[{"condition":"status_id","operator":"is_in","value":"managed"}]',
		searchTerm = 'Freshservice', requestArgs = {search_term: searchTerm, page: '1', per_page: '20'};
		this.setProperties({
			hoveredNodeData: NODE,
			hoveredNodeType: NODE_TYPE,
			reloadRelationshipMap: () => {},
			clearMap: () => {},
		});

		await render(hbs`<RelationshipMap::RelationshipSidePanes
			@toggleModal			= 	{{true}}
			@isAddModal				= 	{{true}}
			@reloadRelationshipMap	=	{{this.reloadRelationshipMap}}
			@clearMap				=	{{this.clearMap}}
			@currentNodeData		= 	{{this.hoveredNodeData}}
			@hoveredNodeType		=	{{this.hoveredNodeType}}
		/>`);
		this.server.get('/api/_/applications', (schema, request) => mockRequest(request.queryParams, schema), 200);
		await map.formUtils.selectSingle('entityType', 4);
		await map.searchNode(searchTerm);
		assert.equal(map.assetsList[0].assetName, searchTerm, 'Search result populated');
		assert.ok(mockRequest.calledWithMatch(requestArgs), "API is triggered and arguments matched");
		assert.ok(map.isSubEntityTypeDropdownVisible, "Sub entity dropdown is visible");
		await map.formUtils.selectSingle('subEntityType', 1);
		requestArgs['filter'] = filterParam;
		await map.searchNode(searchTerm);
		assert.ok(mockRequest.calledWithMatch(requestArgs), "API arguments match with status");
	});

});
