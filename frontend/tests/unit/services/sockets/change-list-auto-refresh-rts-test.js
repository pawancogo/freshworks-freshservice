import { test, module, skip } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { addListener, removeListener } from '@ember/object/events';
import moment from 'moment';

import { mockNotifications } from 'freshservice/tests/data/mock-rts-notifications-for-changes-list';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

let M = moment().locale('en');
const mockDates = {
	today		: M.clone().add(1, 'minute').format(),
};

const mockFilterData = {
	'allChangesWithDefaultFilters': {
		"id": 164, "name": "Changes - default filters", "created_at": "2024-02-22T06:40:16-05:00", "updated_at": "2024-02-22T06:45:10-05:00", "visibility": 3, "group_id": null,
		"query_hash": [
			{ "condition": "workspace_id", "operator": "is", "value": "2", "type": "default" },
			{ "condition": "requester_id", "operator": "is_in", "value": [{ "id": 44, "name": "Manish Agrawal(Me)" }], "type": "default" },
			{ "condition": "change_type", "operator": "is_in", "value": ["2"], "type": "default" },
			{ "condition": "status", "operator": "is_in", "value": ["1"], "type": "default" },
			{ "condition": "priority", "operator": "is_in", "value": ["2"], "type": "default" },
			{ "condition": "impact", "operator": "is_in", "value": ["2"], "type": "default" },
			{ "condition": "risk", "operator": "is_in", "value": ["2"], "type": "default" },
			{ "condition": "group_id", "operator": "is_in", "value": ["68"], "type": "default" },
			{ "condition": "agent_id", "operator": "is_in", "value": ["0" ], "type": "default" },
			{ "condition": "planned_start_date", "operator": "is_greater_than", "value": "week", "type": "default" },
			{ "condition": "planned_end_date", "operator": "is_greater_than", "value": "today", "type": "default" },
			{ "condition": "department_id", "operator": "is_in", "value": ["56"], "type": "default" },
			{ "condition": "category", "operator": "is", "value": "Office Applications", "type": "default" },
			{ "condition": "sub_category", "operator": "is", "value": "HR", "type": "default" },
			{ "condition": "item_category", "operator": "is", "value": "Oracle", "type": "default" },
			{ "condition": "created_at", "operator": "is_greater_than", "value": "six_months", "type": "default" },
			{ "condition": "approval_status", "operator": "is_in", "value": ["4"], "type": "default" }
		],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allChangesWithCustomFilters': {
		"id": 165, "name": "Changes - custom filters", "created_at": "2024-02-22T06:40:16-05:00", "updated_at": "2024-02-22T06:45:10-05:00", "visibility": 3, "group_id": null,
		"query_hash": [
			{ "value":"2","condition":"workspace_id","operator":"is","type":"default" },
			{ "value":[{ "id":11,"value":"Andrea's Laptop","asset_tag":"ASSET-1","serial_number":"FRSHW1234" }],"condition":"lf_cf_lookup_assets","type":"custom_field","operator":"is_in","datasource":4},
			{ "value":{ "from": "2024-01-21T00:00:00-05:00", "to": "2024-01-31T00:00:00-05:00" },"condition":"custom_change_date","type":"custom_field","operator":"is_greater_than" },
			{ "value":[{ "id":"42" }],"condition":"lf_cf_lookup_location","type":"custom_field","operator":"is_in","datasource":1},
			{ "value":[{ "id":47,"value":"Jack <jack@freshservice.com>","email":"jack@freshservice.com" }],"condition":"lf_cf_lookup_requesters","type":"custom_field","operator":"is_in","datasource":2},
			{ "value":[{ "id":44,"value":"Manish Agrawal (Me) <manish.agrawal@freshworks.com>","email":"manish.agrawal@freshworks.com" }],"condition":"lf_cf_lookup_agents","type":"custom_field","operator":"is_in","datasource":3},
			{ "value":[{ "id":44,"value":"Manish Agrawal (Me) <manish.agrawal@freshworks.com>","email":"manish.agrawal@freshworks.com" }],"condition":"lf_cf_lookup_all_users","type":"custom_field","operator":"is_in","datasource":5},
			{ "value":[{ "id":56,"value":"IT" }],"condition":"lf_cf_lookup_departments","type":"custom_field","operator":"is_in","datasource":6},
			{ "value":["Second Choice"],"condition":"cust_dropdown","type":"custom_field","operator":"is_in" },
			{ "value":"category 1","condition":"cust_nested_field_1","type":"custom_field","operator":"is" },
			{ "value":"subcategory 1","condition":"cust_nested_field_2","type":"custom_field","operator":"is" },
			{ "value":"item 1","condition":"cust_nested_field_3","type":"custom_field","operator":"is" },
			{ "value":"six_months","condition":"created_at","operator":"is_greater_than","type":"default" }
		],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	}
};

// Tweak any attribute in a mock notification
const tweakMockNotification = (mNotif, attr, value) => {
	let msg = JSON.parse(mNotif.msg);
	let payload = JSON.parse(msg.payload);
	let extra = JSON.parse(payload.extra);
	let model_properties = JSON.parse(extra.model_properties);
	let model_changes = JSON.parse(extra.model_changes);

	if (attr === 'model_changes') {
		model_changes = value; // if `attr` is `model_changes` then replaces the complete object with value
	} else {
		model_properties[attr] = value;
	}
	return {
		...mNotif,
		msg: JSON.stringify({
			...msg,
			payload: JSON.stringify({
				...payload,
				extra: JSON.stringify({
					...extra,
					model_changes: JSON.stringify(model_changes),
					model_properties: JSON.stringify(model_properties)
				})
			})
		})
	};
};

module('Unit | Service | sockets/change-list-auto-refresh-rts', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	hooks.before(function () {
		// shorthand for findRecord + service.updateFilters
		this.updateFilters = async function (view) {
			const currentView = await this.store.findRecord('change-filter', view);
			this.service.updateFilters(currentView);
		};
	});

	hooks.beforeEach(function () {
		const chgListArRtsService = this.owner.factoryFor('service:sockets.change-list-auto-refresh-rts');
		this.service = chgListArRtsService.create();
		this.getSubscribedChannels = () => this.service._rtsChannels.map((ch) => ch.channelName);
		this.store = this.owner.lookup('service:store');
		stubCurrentUser({
			groups_and_scope_with_view_change_privilege: {
				scope: { all: { ws: [2]} }
			}
		});
	});

	///------ 1 Channel name check with different scopes

	// 1.5
	test(`ESM - Check channel names for 'all' and 'group' scope`, async function (assert) {
		stubCurrentUser({
			groups_and_scope_with_view_change_privilege: {
				scope: { all: { ws: [1, 2] }, group: { gp: [1, 2] } },
				groups: []
			}
		});
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_change_list_group_1', 'fs_change_list_group_2', 'fs_change_list_user_1', 'fs_change_list_ws_1', 'fs_change_list_ws_2'],
			`For 'all' and 'group' scope - channel name are as expected`);
	});

	// 1.6
	test(`ESM - Check channel names for 'all' and 'group'(>10 groups) scope`, async function (assert) {
		stubCurrentUser({
			groups_and_scope_with_view_change_privilege: {
				scope: { all: { ws: [1, 2]}, group: { gp: [...Array(11).keys()], ws: [...Array(11).keys()] } },
				groups: []
			}
		});
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_change_list_global'],
			`For 'all' and 'group'(>10 groups) scope - channel name is 'fs_change_list_global' as expected`);
	});

	// 1.7
	test(`ESM - Check channel names for 'assigned' scope`, async function (assert) {
		stubCurrentUser({
			groups_and_scope_with_view_change_privilege: {
				scope: { assigned: { ws: [1, 2]} },
				groups: []
			}
		});
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_change_list_user_1'],
			`For 'assigned' scope - channel name is 'fs_change_list_user_1' as expected`);
	});

	///------ 2 Incoming notification data checks

	// 2.1 direct case when notification target change is already present in the view
	test(`Check 'change_update' notification data with 'all' scope and when in 'my_open' view and target change is already present in the table view`, async function (assert) {
		assert.expect(3);
		const done = assert.async();
		this.server.loadFixtures('change-filters');
		const incomingNotification = mockNotifications['change_update'];
		this.callback = () => {
			assert.ok(true, `'changes::updated' event raised & received as expected`);
			done();
		};
		addListener(this.service, 'changes::updated', this.callback);
		await this.updateFilters('my_open');
		this.service.currentEntities(['13']); // change is present in table view, and matches that of the incoming notification

		// Act
		this.service._autoRefreshMessageHandler(incomingNotification);

		// Assert
		assert.deepEqual(this.service.updatedChanges, ['13'], 'Valid notification data extracted, as expected');
		assert.equal(this.service.matchedFilterCount, undefined, `Since the change is present in current view, notif.data parsing, was not necessary and done as expected`);
		removeListener(this.service, 'changes::updated', this.callback);
	});

	// 2.2 notification_type = change_update
	skip(`Check 'change_update' notification data with 'all' scope and when in 'my_open' view and target change is not present in the table`, async function (assert) {
		this.server.loadFixtures('change-filters');
		const incomingNotification = mockNotifications['change_update'];
		await this.updateFilters('my_open');

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.updatedChanges, ['13'], 'Valid notification data extracted, as expected');
		assert.equal(this.service.matchedFilterCount, 3, `Since the change is not present in current view, notif.data was parsed as expected`);
	});

	// 2.3 notification_type = change_create
	skip(`Check 'change_create' notification data with 'all' scope and when in 'my_open' view and target change is not present in the table`, async function (assert) {
		this.server.loadFixtures('change-filters');
		const incomingNotification = mockNotifications['change_create'];
		await this.updateFilters('my_open');

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.createdChanges, ['14'], 'Valid notification data extracted, as expected');
		assert.equal(this.service.matchedFilterCount, 3, `Since the change is not present in current view, notif.data was parsed as expected`);
	});

	// 2.4 notification_type = change_update with all default filters
	skip(`Check 'change_update' notification data with 'all' scope and when in 'my_open' view and notif.data matches default filters`, async function (assert) {
		this.server.create('change-filter', mockFilterData.allChangesWithDefaultFilters);
		let incomingNotification = mockNotifications['change_update-default-filters'];
		incomingNotification = tweakMockNotification(incomingNotification, 'planned_start_date', mockDates.today); // `this week` filter
		incomingNotification = tweakMockNotification(incomingNotification, 'planned_end_date', mockDates.today); // `today` filter
		await this.updateFilters(164);

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.updatedChanges, ['14'], 'Valid notification data extracted, as expected');
		assert.equal(this.service.matchedFilterCount, 17, `Since the change is not present in current view, notif.data was parsed as expected`);
	});

	// 2.5 notification_type = change_update with all custom filters
	skip(`Check 'change_update' notification data with 'all' scope and when in 'my_open' view and notif.data matches custom filters`, async function (assert) {
		this.server.create('change-filter', mockFilterData.allChangesWithCustomFilters);
		const incomingNotification = mockNotifications['change_update-custom-filters'];
		await this.updateFilters(165);

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.updatedChanges, ['13'], 'Valid notification data extracted, as expected');
		assert.equal(this.service.matchedFilterCount, 13, `Since the change is not present in current view, notif.data was parsed as expected`);
	});

	// 2.5 notification_type = change_update with empty model_changes
	test(`Check 'change_update' notification data with 'all' scope and when in 'my_open' view and notif.data has empty model_changes`, async function (assert) {
		this.server.loadFixtures('change-filters');
		let incomingNotification = mockNotifications['change_update'];
		incomingNotification = tweakMockNotification(incomingNotification, 'model_changes', null);
		await this.updateFilters('my_open');

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.updatedChanges, [],
			`Notification is skipped since notif.data (model_changes={}), as expected`);
	});

	// 2.6 notification_type = change_update with `deleted`
	test(`Check 'change_update' notification data with 'all' scope and when in 'my_open' view and notif.data has deleted=true`, async function (assert) {
		this.server.loadFixtures('change-filters');
		const incomingNotification = mockNotifications['change_update-deleted'];
		await this.updateFilters('my_open');

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.updatedChanges, [],
			`Notification is skipped since notif.data (deleted=true) and current filter view is not trash, as expected`);
	});

	// 2.7 notification_type = itil_note_create
	test(`Check 'itil_note_create' associated event notification data with 'all' scope and when in 'my_open' view`, async function (assert) {
		this.server.loadFixtures('change-filters');
		const incomingNotification = mockNotifications['change_update-note-create'];
		await this.updateFilters('my_open');

		this.service._autoRefreshMessageHandler(incomingNotification);

		assert.deepEqual(this.service.updatedChanges, [],
			`Notification is skipped since notif.type is itil_note_create, as expected`);
	});

	///------ 3.0 Permission checks for skipping incoming notification
	// 3.1 scope=group [ESM]
	test(`[ESM] Should skip notification when agent scope is 'group' with 'groups_and_scope_with_view_change_privilege' set and incoming notification group_id doesn't match`, async function (assert) {
		stubCurrentUser({
			groups_and_scope_with_view_change_privilege: {
				scope: { group: { ws: [2]} },
				groups: [1]
			}
		});
		let incomingNotification = mockNotifications['change_update'];

		this.service._autoRefreshMessageHandler(incomingNotification); // notif change group_id != 1

		assert.deepEqual(this.service.updatedChanges, [],
			'Notification is skipped for change update notification, since notif.group_id is not accessible by the agent, as expected'
		);
	});

	// 3.2 scope=assigned [ESM]
	test(`[ESM] Should skip notification when agent scope is 'assigned' with 'groups_and_scope_with_view_change_privilege' set and incoming notification owner_id doesn't match`, async function (assert) {
		let incomingNotification = mockNotifications['change_update'];

		this.service._autoRefreshMessageHandler(incomingNotification); // notif change owner_id = null

		assert.deepEqual(this.service.updatedChanges, [],
			'Notification is skipped for change update notification, since notif.owner_id = null, as expected'
		);
	});
});
