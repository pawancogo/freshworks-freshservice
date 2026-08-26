import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Controller | associate-asset', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	let controller,
		sinon,
		iframeService,
		channelName = 'assetAssociation',
		origin = window.location.origin,
		mockEventData = {
			origin: origin,
			data: {
				channel: channelName,
				payload: {
					displayIds: [1, 2, 3],
				},
			},
		};

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		controller = this.owner.lookup('controller:assets/associate-asset');
		iframeService = this.owner.lookup('service:iframe');
		stubCurrentAccount();
	});

	test('should have correct initial tracked property values', function (assert) {
		assert.notOk(controller.toggleAssetModel, 'toggleAssetModel should be false on init');
		assert.deepEqual(controller.assetsToAssociate, [], 'assetsToAssociate should be empty on init');
		assert.false(controller.sendSelectedAsRecord, 'sendSelectedAsRecord should be false on init');
	});

	test('should invoke registered callbacks on iframe event', function (assert) {
		controller.set('moduleName', 'ticket');
		sinon.spy(controller.marketplaceAdapter, 'publishEvent');
		assert.notOk(controller.toggleAssetModel, 'ToggleAssetModal should be false on init');
		assert.deepEqual(controller.assetsToAssociate, [], 'assetsToAssociate should be empty on init');

		mockEventData.data.action = 'open';
		iframeService.onIframeEvent(mockEventData);
		assert.ok(
			controller.get('sidePaneVisible') && controller.get('toggleAssetModel'),
			'Sidepane is visible'
		);
		mockEventData.data.action = 'updated';

		iframeService.onIframeEvent(mockEventData);
		assert.equal(
			controller.get('displayIdsAssociated'),
			mockEventData.data.payload.displayIds,
			'Display ids are updated'
		);
	});

	test('should send iframe events on associate asset', function (assert) {
		const postMessageEvent = sinon.spy(window.parent, 'postMessage'),
			asset = {
				asset_id: 1,
				display_id: 1,
				name: 'Asset 1',
			},
			expectedPayload = {
				action: 'updated',
				channel: channelName,
				payload: [
					{
						id: asset.asset_id,
						displayId: asset.display_id,
						name: 'Asset 1',
					},
				],
			};
		controller.onAssetAssociate([asset]);
		assert.ok(
			postMessageEvent.calledWithExactly(expectedPayload, origin),
			'Associate asset event is sent to parent window'
		);

		expectedPayload.action = 'close';
		expectedPayload.payload = { added: false };
		assert.ok(controller.initialized, 'initialized should return true if no requesterId is sent');
		assert.ok(
			postMessageEvent.calledWithExactly(expectedPayload, origin),
			'Close Modal event is sent to parent window'
		);
	});

	test('should fetch requester if requesterId is present in querparam', async function (assert) {
		const requesterId = 1,
			store = this.owner.lookup('service:store'),
			fetchRequester = sinon
				.stub(store, 'findRecord')
				.returns(Promise.resolve({ id: requesterId }));
		controller.set('requesterId', requesterId);
		controller.onRouteChange();
		assert.ok(
			fetchRequester.calledOnceWithExactly('user', 1),
			'Requester is fetched'
		);
	});

	test('it initialized', function(assert) {
		controller.set('requesterId', 1);
		controller.set('fetchRequester.lastPerformed', { isFinished: true });
		assert.ok(controller.initialized, 'initialized should return true');
	});

	test('it filterExistingAssociatedAssets', function(assert) {
		const displayIdList = [1,2,3];
		controller.set('displayIdsAssociated', displayIdList);
		assert.deepEqual(controller.filterExistingAssociatedAssets, displayIdList.map(displayId => ({display_id: displayId})));
		controller.set('displayIdsAssociated', null);
		assert.deepEqual(controller.filterExistingAssociatedAssets, []);
	});

	test('it assetOptionIdToSelect', function(assert) {
		controller.set('isLoaner', true);
		controller.set('assetTypeId', 1);
		assert.ok(controller.assetOptionIdToSelect, 1, 'Should select asset type Id if loaner service request');
		controller.set('ticketRequester', {id : 1, deleted: true});
		controller.set('isLoaner', false);
		assert.equal(controller.assetOptionIdToSelect, 'all', 'should default to all if requester Id is system user');
		controller.set('ticketRequester', { id: 1 });
		assert.equal(controller.assetOptionIdToSelect, 1, 'should select tickets requester Id if not system user');
	});

	test('it assetListFilterParams', function(assert) {
		controller.set('entityId', 1);
		controller.set('isLoaner', true);
		assert.equal(controller.assetListFilterParams, `filter_type=loaner_filter&ticket_id=1`, 'If loaner request should send loaner_filter as param');
		controller.set('isLoaner', false);
		assert.equal(controller.assetListFilterParams, `filter_type=ticket_filter&ticket_id=1`, 'If not loaner request should send ticket_filter as param');
	});

	test('it requesterFilterOptions', function(assert) {
		let payload = {
				id: 1,
				label: this.intl.t('fs.tickets.assets.requester_assets', {requester: 'testRequester'}),
				value: "requester_id"
			};
		controller.set('ticketRequester', {
			id: 1, name: 'testRequester'
		});
		assert.deepEqual(controller.requesterFilterOptions, payload, 'should return ticket requester as preselected option');
		controller.set('ticketRequester.isSystem', true);
		assert.notOk(controller.requesterFilterOptions, 'should return null if ticket requester is system user');
	});

	test('it onAssociateAssetModalInit', function(assert) {
		const associateAssetModal = {};
		controller.onAssociateAssetModalInit(associateAssetModal);
		assert.equal(controller.associateAssetModal, associateAssetModal, 'should set associateAssetModal on init');
	});

	test('should set sendSelectedAsRecord from payload', function(assert) {
		// Test that sendSelectedAsRecord is set from payload in onAssetAssociateModalOpen
		mockEventData.data.action = 'open';
		mockEventData.data.payload.sendSelectedAsRecord = true;
		
		iframeService.onIframeEvent(mockEventData);
		
		assert.ok(controller.sendSelectedAsRecord, 'sendSelectedAsRecord should be set to true from payload');
		
		// Reset and test with false/undefined
		mockEventData.data.payload.sendSelectedAsRecord = false;
		iframeService.onIframeEvent(mockEventData);
		
		assert.notOk(controller.sendSelectedAsRecord, 'sendSelectedAsRecord should be set to false');
	});

	test('should send iframe events on D42 asset associate', function(assert) {
		const postMessageEvent = sinon.spy(window.parent, 'postMessage');
		const associationData = {
			device_ids: ['dev-1', 'dev-2'],
			type: 'devices'
		};
		const expectedPayload = {
			action: 'updated',
			channel: channelName,
			payload: associationData,
		};
		
		controller.onD42AssetAssociate(associationData);
		
		assert.ok(
			postMessageEvent.calledWithExactly(expectedPayload, origin),
			'D42 Associate asset event is sent to parent window'
		);
		
		expectedPayload.action = 'close';
		expectedPayload.payload = { added: false };
		assert.ok(
			postMessageEvent.calledWithExactly(expectedPayload, origin),
			'Close Modal event is sent after D42 association'
		);
	});

});
