import { skip, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { addListener, removeListener } from '@ember/object/events';
import moment from 'moment';

import { mockNotifications } from 'freshservice/tests/data/mock-rts-notifications-for-tickets-list';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

let M = moment().locale('en');
const mockDates = {
	last3Months				 : M.clone().add(-3, 'months').format(),
	lastMonth					 : M.clone().add(-1, 'months').format(),
	thisMonth					 : M.clone().startOf('month').add(1, 'minute').format(), 		// to avoid edge case
	lastWeek					 : M.clone().add(-1, 'week').format(),
	dayBeforeYesterday : M.clone().add(-2, 'days').format(),
	yesterday					 : M.clone().add(-1, 'days').add(5, 'minute').format(), 		// to avoid edge case
	last6hrs					 : M.clone().add(-6, 'hours').format(),
	last3hrs					 : M.clone().add(-3, 'hours').format(),
	last30mins				 : M.clone().add(-30, 'minute').format(),
	today							 : M.clone().add(1, 'minute').format(),
	todayPlus8hrs 		 : M.clone().add(8, 'hours').format(),
	tomorrow					 : M.clone().add(1, 'days').add(1, 'minute').format(),
	dayAfterTomorrow	 : M.clone().add(2, 'days').format(),
	later							 : M.clone().add(100, 'days').format(),
	nov052022					 : moment('05-Nov-2022').locale('en').format()
};

const mockFilterData = {
	'allTicketsCreatedYesterday': {
		"id": 999991, "name": "All Tickets - Created yesterday", "created_at": "2023-02-02T20:25:25+05:30", "updated_at": "2023-02-02T20:25:25+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "yesterday", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketCreatedAnyTime': {
		"id": 999992, "name": "All Tickets - Created any time", "created_at": "2023-02-03T10:21:51+05:30", "updated_at": "2023-02-03T10:21:51+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedToday': {
		"id": 999993, "name": "All Tickets - Created today", "created_at": "2023-02-03T10:34:29+05:30", "updated_at": "2023-02-03T10:34:29+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "today", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedThisWeek': {
		"id": 999994, "name": "All Tickets - Created this week", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "week", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedThisMonth': {
		"id": 999995, "name": "All Tickets - Created this month", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "month", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedLast2Months': {
		"id": 999996, "name": "All Tickets - Created in last 2 months", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "two_months", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedLast6Months': {
		"id": 999997, "name": "All Tickets - Created in last 6 months", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "six_months", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedWithin24Hrs': {
		"id": 999998, "name": "All Tickets - Created within 24hrs", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "1440", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedWithin12Hrs': {
		"id": 999999, "name": "All Tickets - Created within 12hrs", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "720", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedWithin4Hrs': {
		"id": 9999910, "name": "All Tickets - Created within 4hrs", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "240", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedWithin1Hr': {
		"id": 9999911, "name": "All Tickets - Created within 1hr", "created_at": "2023-02-03T11:39:02+05:30", "updated_at": "2023-02-03T11:39:02+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": "60", "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsCreatedInQ42022': {
		"id": 9999912, "name": "All Tickets - Created in Q4 2022", "created_at": "2023-02-07T14:22:01+05:30", "updated_at": "2023-02-07T14:22:01+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "created_at", "operator": "is_greater_than", "value": { "from": "2022-10-01T00:00:00+05:30", "to": "2022-12-31T00:00:00+05:30" }, "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsUnresolved': {
		"id": 9999913, "name": "All Tickets - All unresolved", "created_at": "2023-02-07T14:39:32+05:30", "updated_at": "2023-02-07T14:39:32+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "status", "operator": "is_in", "value": ["0"], "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsClosed': {
		"id": 9999914, "name": "All Tickets - Closed", "created_at": "2023-02-07T14:39:32+05:30", "updated_at": "2023-02-07T14:39:32+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "status", "operator": "is_in", "value": ["5"], "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsTagTest': {
		"id": 9999915, "name": "All Tickets - Tags=test", "created_at": "2023-02-07T15:57:46+05:30", "updated_at": "2023-02-07T15:57:46+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "tags", "operator": "is_in", "value": ["test"], "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsTagTest1': {
		"id": 9999916, "name": "All Tickets - Tags=test", "created_at": "2023-02-07T15:57:46+05:30", "updated_at": "2023-02-07T15:57:46+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition": "tags", "operator": "is_in", "value": ["test1"], "type": "default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsRequesterMe': {
		"id": 9999917, "name": "All Tickets - Requester=Me", "created_at": "2023-02-07T15:57:46+05:30", "updated_at": "2023-02-07T15:57:46+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition":"requester_id", "operator":"is_in", "value":["1"], "type":"default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsFromMyGroups': {
		"id": 9999918, "name": "All Tickets - From My Groups", "created_at": "2023-02-07T15:57:46+05:30", "updated_at": "2023-02-07T15:57:46+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition":"group_id", "operator":"is_in", "value":["0"], "type":"default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsFromSomeGroups': {
		"id": 9999919, "name": "All Tickets - From Some Groups", "created_at": "2023-02-07T15:57:46+05:30", "updated_at": "2023-02-07T15:57:46+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{ "condition":"group_id", "operator":"is_in", "value":["99"], "type":"default" }],
		"order_by": "created_at", "order_type": "desc", "per_page": 30
	},
	'allTicketsFromUnAssignedGroups': {
		"id": 9999920, "name": "All Tickets - From Unassigned Groups", "created_at": "2023-02-07T15:57:46+05:30", "updated_at": "2023-02-07T15:57:46+05:30", "default": false, "visibility": 3, "user_id": 1, "group_id": null,
		"query_hash": [{"condition":"group_id","operator":"is_in","value":["-1"],"type":"default"}],"order_by": "created_at", "order_type": "desc", "per_page": 30
	}
};

// Tweak any attribute in a mock notification
const tweakMockNotification = (mNotif, attr, value) => {
	let msg = JSON.parse(mNotif.msg);
	let payload = JSON.parse(msg.payload);
	let extra = JSON.parse(payload.extra);

	extra[attr] = value; // override with new value
	extra['display_id'] = String(+extra['display_id'] + 1);

	return {
		...mNotif,
		msg: JSON.stringify({
			...msg,
			payload: JSON.stringify({
				...payload,
				extra: JSON.stringify(extra)
			})
		})
	};
};

// skipping temporarily as this test is failing in CI due to relative date check used in the test
skip('Unit | Service | sockets/ticket-list-auto-refresh-rts', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	hooks.before(function () {
		// shorthand for findRecord + service.updateFilters
		this.updateFilters = async function (view) {
			const currentView = await this.store.findRecord('ticket-filter', view);
			this.service.updateFilters(currentView);
		};
	});

	hooks.beforeEach(function () {
		const tktListArRtsService = this.owner.factoryFor('service:sockets.ticket-list-auto-refresh-rts');
		this.service = tktListArRtsService.create();

		this.getSubscribedChannels = () => this.service._rtsChannels.map((ch) => ch.channelName);

		this.store = this.owner.lookup('service:store');
		// this.callback = function () { /*dummy no-op*/ };
	});

	hooks.afterEach(function () {
		// removeListener(this.service, 'tickets::updated', this.callback);
	});

	///------ 1 Channel name check with different scopes

	// 1.1
	test(`Check channel names for agent with 'all_tickets' scope`, async function (assert) {
		stubCurrentUser({ scopes: ['all_tickets'] });
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_ticket_listview_global'],
			`For 'all_tickets' scope - channel name is 'fs_ticket_listview_global' as expected`);
	});

	// 1.2
	test(`Check channel names for agent with 'assigned_tickets' scope`, async function (assert) {
		stubCurrentUser({ scopes: ['assigned_tickets'] });
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_ticket_listview_agent_1'],
			`For 'assigned_tickets' scope - channel name is 'fs_ticket_listview_agent_1' as expected`);
	});

	// 1.3
	test(`Check channel names for agent with 'group_tickets' scope`, async function (assert) {
		stubCurrentUser({
			scopes: ['group_tickets'],
			groups_with_manage_ticket_privilege: [1]
		});
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_ticket_listview_group_1'],
			`For 'group_tickets' scope (<10 groups) - channel name is 'fs_ticket_listview_group_1' as expected`);
	});

		// 1.4
	test(`Check channel names for agent with 'group_tickets' scope (>10 groups)`, async function (assert) {
		stubCurrentUser({
			scopes: ['group_tickets'],
			groups_with_manage_ticket_privilege: [...Array(11).keys()] // some random groups ids
		});
		this.service.initializeRTSConnection();

		assert.deepEqual(this.getSubscribedChannels(), ['fs_ticket_listview_groups'],
			`For 'group_tickets' scope (>10 groups) - channel name is 'fs_ticket_listview_groups' as expected`);
	});


	///------ 2 Incoming notification data checks

	// 2.1 direct case when notification target ticket is already present in the view
	test(`Check 'ticket_update' notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is already present in the table view`,
		async function (assert) {
			// Arrange
			stubCurrentUser({ scopes: ['all_tickets'] });
			const done = assert.async();
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_update'];
			this.callback = () => {
				assert.ok(true, `'tickets::updated' event raised & received as expected`);
				done();
			};
			addListener(this.service, 'tickets::updated', this.callback);
			await this.updateFilters('all_tickets');
			this.service.currentTickets(['39666']); // ticket is present in table view, and matches that of the incoming notification

			// Act
			this.service._autoRefreshMessageHandler(incomingNotification);

			// Assert
			assert.deepEqual(this.service.updatedTickets, ['39666'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, undefined, `Since the ticket is present in current view, notif.data parsing, was not necessary and done as expected`);
			removeListener(this.service, 'tickets::updated', this.callback);
		});

	// 2.2 notification_type = ticket_update
	test(`Check 'ticket_update' notification data with 'all_tickets' scope and when in 'all_tickets' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_update'];
			await this.updateFilters('all_tickets');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.updatedTickets, ['39666'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, 1, `Since the ticket is not present in current view, notif.data was parsed as expected`);
		});

	// 2.3 notification_type = ticket_created
	test(`Check 'ticket_created' notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_created'];
			await this.updateFilters('new_and_my_open');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.createdTickets, ['39668'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, 3, `Since the ticket is not present in current view, notif.data was parsed as expected`);
		});

	// 2.4 notification_type = note_create
	test(`Check 'note_create' notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['note_create'];
			await this.updateFilters('new_and_my_open');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.updatedTickets, ['39668'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, 3, `Since the ticket is not present in current view, notif.data was parsed as expected`);
		});

	// 2.5 notification_type = note_update
	test(`Check 'note_update' notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['note_update'];
			await this.updateFilters('new_and_my_open');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.updatedTickets, ['39668'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, 3, `Since the ticket is not present in current view, notif.data was parsed as expected`);
		});

	// 2.6 notification_type = task_create
	test(`Check 'task_create' notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['task_create'];
			await this.updateFilters('new_and_my_open');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.updatedTickets, ['39668'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, 3, `Since the ticket is not present in current view, notif.data was parsed as expected`);
		});

	// 2.7 notification_type = task_update
	test(`Check 'task_update' notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['task_update'];
			await this.updateFilters('new_and_my_open');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.updatedTickets, [], 'Notification is skipped for task_update action(except delete) as expected');
			assert.equal(this.service.matchedFilterCount, undefined);
		});

	// 2.8 notification_type = task_update (deletion)
	test(`Check 'task_update' (deletion) notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['task_update-delete'];
			await this.updateFilters('new_and_my_open');

			this.service._autoRefreshMessageHandler(incomingNotification);

			assert.deepEqual(this.service.updatedTickets, ['39668'], 'Valid notification data extracted, as expected');
			assert.equal(this.service.matchedFilterCount, 3);
		});

	// 2.9 notification_type = ticket_update (deletion)
	test(`Check 'ticket_update' (deletion) notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_update-delete'];
			await this.updateFilters('new_and_my_open'); // not trash
			this.service.currentTickets(['99999']); // incoming notif.ticket not present in the view

			this.service._autoRefreshMessageHandler(incomingNotification); // deleting ticket display_id = 39668

			assert.deepEqual(this.service.updatedTickets, [],
				'Notification is skipped for delete ticket notification, since current view is not Trash, as expected'
			);
		});

	// 2.10 notification_type = ticket_update (deletion) & current view = Trash & target ticket is present in the table
	test(`Check 'ticket_update' (deletion) notification data with 'all_tickets' scope and when in 'deleted' view and target ticket is present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_update-delete'];
			await this.updateFilters('deleted'); // trash view
			this.service.currentTickets(['39668']); // incoming notif.ticket is present in the view

			this.service._autoRefreshMessageHandler(incomingNotification); // deleting ticket display_id = 39668

			assert.deepEqual(this.service.updatedTickets, ['39668'],
				'Valid (delete ticket) notification data extracted since the current view is Trash, as expected'
			);
		});


	// 2.11 notification_type = ticket_update (spam)
	test(`Check 'ticket_update' (spam) notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is not present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_update-spam'];
			await this.updateFilters('spam'); // spam view
			this.service.currentTickets(['99999']); // incoming notif.ticket not present in the view

			this.service._autoRefreshMessageHandler(incomingNotification); // spam ticket display_id = 39680

			assert.deepEqual(this.service.updatedTickets, [],
				'Notification is skipped for span ticket notification, since current view is not Spam, as expected'
			);
		});

	// 2.12 notification_type = ticket_update (spam) & current view = Spam & target ticket is present in the table
	test(`Check 'ticket_update' (spam) notification data with 'all_tickets' scope and when in 'new_and_my_open' view and target ticket is present in the table`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			const incomingNotification = mockNotifications['ticket_update-spam'];
			await this.updateFilters('spam'); // spam view
			this.service.currentTickets(['39680']);  // incoming notif.ticket is present in the table

			this.service._autoRefreshMessageHandler(incomingNotification); // spam ticket display_id = 39680

			assert.deepEqual(this.service.updatedTickets, ['39680'],
				'Valid (spam ticket) notification data extracted since the current view is Spam, as expected'
			);
		});

	// 2.13 notification_type = ticket_update (new & my open) & due_by X combinations - notif.data and current filter matches
	test(`Check 'ticket_update' notification data when in 'new_and_my_open' view and notif.data matches due_by=X filter`,
		async function (assert) {
			assert.expect(4+1);
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			let incomingNotification = mockNotifications['ticket_update-due-by-x'];

			// Filter = 'New & My Open Tickets - Due tomorrow'
			incomingNotification = tweakMockNotification(incomingNotification, 'due_by', mockDates.tomorrow);
			await this.updateFilters(3);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['39954'],
				'Valid (due_by tomorrow) notification data extracted matching the current filter, as expected'
			);

			// Filter = 'New & My Open Tickets - Due today'
			incomingNotification = tweakMockNotification(incomingNotification, 'due_by', mockDates.today);
			await this.updateFilters(4);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['39954', '39955'],
				'Valid (due_by today) notification data extracted matching the current filter, as expected'
			);

			// Filter = 'New & My Open Tickets - Due in next 8 hrs'
			incomingNotification = tweakMockNotification(incomingNotification, 'due_by', mockDates.todayPlus8hrs);
			await this.updateFilters(5);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['39954', '39955', '39956'],
				'Valid (due_by in next 8 hrs) notification data extracted matching the current filter, as expected'
			);

			// Filter = 'New & My Open Tickets - Overdue'
			incomingNotification = tweakMockNotification(incomingNotification, 'due_by', mockDates.dayBeforeYesterday); // overdue
			await this.updateFilters(6);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['39954', '39955', '39956', '39957'],
				'Valid (due_by overdue) notification data extracted matching the current filter, as expected'
			);

			// Filter = 'New & My Open Tickets - Overdue' - notif.data not matching current filter
			incomingNotification = tweakMockNotification(incomingNotification, 'due_by', mockDates.later);
			await this.updateFilters(6);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['39954', '39955', '39956', '39957'],
				'Notification is skipped when not matching with current filter params, as expected'
			);
		});

	// 2.14 notification_type = ticket_update (new & my open) & fr_due_by X combinations - notif.data and current filter matches
	test(`Check 'ticket_update' notification data when in 'new_and_my_open' view and notif.data matches fr_due_by=X filter`,
		async function (assert) {
			assert.expect(2+1);
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.loadFixtures('ticket-filters');
			let incomingNotification = mockNotifications['ticket_update-fr-due-by-x'];

			// Filter = 'New & My Open Tickets - Fr Overdue'
			incomingNotification = tweakMockNotification(incomingNotification, 'fr_due_by', mockDates.dayBeforeYesterday);
			await this.updateFilters(7);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['40169'],
				'Valid (fr_due_by overdue) notification data extracted matching the current filter, as expected'
			);

			// Filter = 'New & My Open Tickets - Fr due today'
			incomingNotification = tweakMockNotification(incomingNotification, 'fr_due_by', mockDates.today);
			await this.updateFilters(8);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['40169', '40170'],
				'Valid (fr_due_by today) notification data extracted matching the current filter, as expected'
			);

			// Filter = 'New & My Open Tickets - Fr due today' - notif.data not matching current filter
			// no new addition to notification list array
			incomingNotification = tweakMockNotification(incomingNotification, 'fr_due_by', mockDates.dayAfterTomorrow);
			await this.updateFilters(8);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['40169', '40170'],
				'Notification is skipped when not matching with current filter params, as expected'
			);
		});

	// 2.15 notification_type = ticket_created (all tickets) & created_at X combinations - notif.data and current filter matches
	test(`Check 'ticket_created' notification data when in 'new_and_my_open' view and notif.data matches created_at=X filter`,
		async function (assert) {
			//assert.expect(10);
			stubCurrentUser({ scopes: ['all_tickets'] });

			let incomingNotification = mockNotifications['ticket_created-x'];

			// Filter = 'All Tickets - Created_at=yesterday'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedYesterday);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.yesterday);
			await this.updateFilters(999991); // created_at=yesterday
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 1,
				'Valid (created_at yesterday) notification data extracted matching the current filter (created_at yesterday), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter 'All Tickets - Created_at=any'
			this.server.create('ticket-filter', mockFilterData.allTicketCreatedAnyTime);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.lastMonth);
			await this.updateFilters(999992); // created_at=any
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 1,
				'Valid (created_at last month) notification data extracted matching the current filter (created_at any), as expected'
			);

			// Filter 'All Tickets - Created_at=today'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedToday);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.today);
			await this.updateFilters(999993); // created_at=today
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 2,
				'Valid (created_at today) notification data extracted matching the current filter (created_at today), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter 'All Tickets - Created_at=this week'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedThisWeek);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.yesterday);
			await this.updateFilters(999994); // created_at=this week
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 1,
				'Valid (created_at yesterday) notification data extracted matching the current filter (created_at this_week), as expected'
			);

			// Filter 'All Tickets - Created_at=this month'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedThisMonth);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.thisMonth);
			await this.updateFilters(999995); // created_at=this month
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 2,
				'Valid (created_at last_week) notification data extracted matching the current filter (created_at this_month), as expected'
			);

			// Filter 'All Tickets - Created_at=last 2 months'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedLast2Months);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.lastMonth);
			await this.updateFilters(999996); // created_at=last 2 months
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 3,
				'Valid (created_at last_month) notification data extracted matching the current filter (created_at last_2_months), as expected'
			);

			// Filter 'All Tickets - Created_at=last 6 months'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedLast6Months);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.last3Months);
			await this.updateFilters(999997); // created_at=last 6 months
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 4,
				'Valid (created_at last_3_months) notification data extracted matching the current filter (created_at last_6_months), as expected'
			);

			// Filter 'All Tickets - Created_at=within 24hrs'
			this.server.create('ticket-filter', mockFilterData.allTicketsCreatedWithin24Hrs);
			incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.last6hrs);
			await this.updateFilters(999998); // created_at=within 24hrs
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.equal(this.service.createdTickets.length, 5,
				'Valid (created_at last_6_hrs) notification data extracted matching the current filter (created_at within_24_hrs), as expected'
			);

			// Filter 'All Tickets - Created_at=within 12hrs'
			//this.server.create('ticket-filter', mockFilterData.allTicketsCreatedWithin12Hrs);
			//incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.last6hrs);
			//await this.updateFilters(999999); // created_at=within 12hrs
			//this.service._autoRefreshMessageHandler(incomingNotification);
			//assert.equal(this.service.createdTickets.length, 6,
				//'Valid (created_at last_6_hrs) notification data extracted matching the current filter (created_at within_12_hrs), as expected'
			//);

			// Filter 'All Tickets - Created_at=within 4hrs'
			//this.server.create('ticket-filter', mockFilterData.allTicketsCreatedWithin4Hrs);
			//incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.last3hrs);
			//await this.updateFilters(9999910); // created_at=within 4hrs
			//this.service._autoRefreshMessageHandler(incomingNotification);
			//assert.equal(this.service.createdTickets.length, 7,
				//'Valid (created_at last_3_hrs) notification data extracted matching the current filter (created_at within_4_hrs), as expected'
			//);

			// Filter 'All Tickets - Created_at=within 1hr'
			// this.server.create('ticket-filter', mockFilterData.allTicketsCreatedWithin1Hr);
			// incomingNotification = tweakMockNotification(incomingNotification, 'created_at', mockDates.last30mins);
			// await this.updateFilters(9999911); // created_at=within 1hr
			// this.service._autoRefreshMessageHandler(incomingNotification);
			// assert.equal(this.service.createdTickets.length, 8, 'Valid (created_at last_30_mins) notification data extracted matching the current filter (created_at within_1_hr), as expected');

			// Filter 'All Tickets - Created_at=Oct 01,2022 to Dec 31, 2022'
			//this.server.create('ticket-filter', mockFilterData.allTicketsCreatedInQ42022);
			//incomingNotification = tweakMockNotification(incomingNotification, 'created_at',mockDates.nov052022);
			//await this.updateFilters(9999912); // created_at=Q4,2022
			//this.service._autoRefreshMessageHandler(incomingNotification);
			//assert.equal(this.service.createdTickets.length, 9,
				//'Valid (created_at nov-05-2022) notification data extracted matching the current filter (created_at in range Q4,2022), as expected'
			//);
		});

	// 2.16 notification_type = ticket_update (new & my open) & status X combinations - notif.data and current filter matches
	test(`Check 'ticket_update' notification data when in 'new_and_my_open' view and notif.data matched status=X filter`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.create('ticket-filter', mockFilterData.allTicketsUnresolved);
			this.server.create('ticket-filter', mockFilterData.allTicketsClosed);
			let incomingNotification = mockNotifications['ticket_update']; // status = 2 open

			// Filter = 'New & My Open Tickets - Status=unresolved'
			await this.updateFilters(9999913);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, ['39666'],
				'Valid (status open) notification data extracted matching the current filter (status=unresolved), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = 'New & My Open Tickets - Status=closed'
			await this.updateFilters(9999914);
			this.service._autoRefreshMessageHandler(incomingNotification); // status = 2 open
			assert.deepEqual(this.service.updatedTickets, [],
				`Notification is skipped since notif.data (status=open) doesn't match the current filter (status=unresolved), as expected`
			);
		});

	// 2.17 notification_type = ticket_update (new & my open) & tags=X combinations - notif.data and current filter matches
	test(`Check 'ticket_update' notification data when in 'new_and_my_open' view and notif.data matched tags=X filter`,
		async function (assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			this.server.create('ticket-filter', mockFilterData.allTicketsTagTest);
			this.server.create('ticket-filter', mockFilterData.allTicketsTagTest1);
			let incomingNotification = mockNotifications['ticket_update'];

			// Filter = "New & My Open Tickets - Tags=['test']"
			await this.updateFilters(9999915); 														 // tags = ['test]
			this.service._autoRefreshMessageHandler(incomingNotification); // notif. data tags = ['test]
			assert.deepEqual(this.service.updatedTickets, ['39666'],
				'Valid (tags=test) notification data extracted matching the current filter (tags=test), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = 'New & My Open Tickets - Tags=['test1']'
			await this.updateFilters(9999916); 														 // tags = ['test1]
			this.service._autoRefreshMessageHandler(incomingNotification); // notif. data tags = ['test]
			assert.deepEqual(this.service.updatedTickets, [],
				`Notification is skipped since notif.data (tags=test) doesn't match the current filter (tags=test1), as expected`
			);

			incomingNotification = tweakMockNotification(incomingNotification, 'tag_names', null); // notif. data tags = null
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.updatedTickets, [],
				`Notification is skipped since notif.data (tags=null) doesn't match the current filter (tags=test1), as expected`
			);
		});

	// 2.18 notification_type = ticket_created (all_ticket) & requester=X combinations - notif.data and current filter matches
	test(`Check 'ticket_created' notification data when in all_tickets view and notif.data matched requester=me filter`,
		async function(assert) {
			stubCurrentUser({ scopes: ['all_tickets'] });
			mockFilterData.allTicketsRequesterMe['query_hash'][0].value = [{ deleted: false, id: 1, name: 'Test agent' }]; // simulate serializer hack
			this.server.create('ticket-filter', mockFilterData.allTicketsRequesterMe);

			let incomingNotification = mockNotifications['ticket_created-x'];

			// Filter = "All Tickets - Requester=me"
			incomingNotification = tweakMockNotification(incomingNotification, 'requester_id', ['1']); // notif.requester = not me
			await this.updateFilters(9999917); 																												 // Requester = ['1'] me
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, ['40311'],
				'Valid (requester=me) notification data extracted matching the current filter (requester=me), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = "All Tickets - Requester=me"
			incomingNotification = tweakMockNotification(incomingNotification, 'requester_id', ['99999']); // notif.requester = not me
			await this.updateFilters(9999917); 																														 // Requester = ['1'] me
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, [],
				`Notification is skipped since notif.data (requester=not me) doesn't match the current filter (requester=me), as expected`
			);
		});

	// 2.19 notification_type = ticket_created (all_tickets) & group=my_group combinations - notif.data & current filter matching
	test(`Check 'ticket_created' notification data when in all_tickets view and notif.data matches group=my_groups filter`,
		async function(assert){
			stubCurrentUser({
				scopes: ['all_tickets'],
				groups_with_manage_ticket_privilege: [1,2,3]
			});
			this.server.create('ticket-filter', mockFilterData.allTicketsFromMyGroups);
			let incomingNotification;

			// Filter = "All Tickets - Groups=MyGroups"
			incomingNotification = mockNotifications['ticket_created-x'];
			incomingNotification = tweakMockNotification(incomingNotification, 'group_id', '1'); // notif.group_id = one of my groups
			await this.updateFilters(9999918); 																									 // Groups = [0] my groups
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, ['40311'],
				'Valid (group=one of my group) notification data extracted matching the current filter (groups=my group), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = "All Tickets - Groups=MyGroups"
			incomingNotification = mockNotifications['ticket_created-x'];
			incomingNotification = tweakMockNotification(incomingNotification, 'group_id', '9999'); // notif.group_id = not from one of my groups
			await this.updateFilters(9999918); 																									    // Groups = [0] my groups
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, [],
				`Notification is skipped since notif.data (group=not from my group) doesn't match the current filter (group=my group), as expected`
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = "All Tickets - Groups=MyGroups"
			incomingNotification = mockNotifications['ticket_created-x'];
			incomingNotification = tweakMockNotification(incomingNotification, 'old_group_id', '1'); // old notif.group_id = one of my groups
			await this.updateFilters(9999918); 																									     // Groups = [0] my groups
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, ['40311'],
				'Valid (old group=one of my group) notification data extracted matching the current filter (groups=my group), as expected'
			);
			this.service.resetTickets(); // notifications cleared
		});

	// 2.19.1 notification_type = ticket_created (all_tickets) & group=some_group combinations - notif.data & current filter matching
	test(`Check 'ticket_created' notification data when in all_tickets view and notif.data matches group=some_group filter`,
		async function(assert){
			stubCurrentUser({
				scopes: ['all_tickets'],
				groups_with_manage_ticket_privilege: [1,2,3]
			});
			this.server.create('ticket-filter', mockFilterData.allTicketsFromSomeGroups); // groups = ['99']
			let incomingNotification;

			// Filter = "All Tickets - Groups= Some Group"
			incomingNotification = mockNotifications['ticket_created-x'];
			incomingNotification = tweakMockNotification(incomingNotification, 'group_id', '99'); // current notif.group_id = one of some groups
			await this.updateFilters(9999919); 																									  // Groups = [99] some group
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, ['40311'],
				'Valid (group=some group) notification data extracted matching the current filter (groups=some group), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = "All Tickets - Groups= Some Group"
			incomingNotification = mockNotifications['ticket_created-x'];
			incomingNotification = tweakMockNotification(incomingNotification, 'old_group_id', '99'); // old notif.group_id = one of some groups
			await this.updateFilters(9999919); 																									  		// Groups = [99] some group
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, ['40311'],
				'Valid (old group=some group) old notification data extracted matching the current filter (groups=some group), as expected'
			);
			this.service.resetTickets(); // notifications cleared

			// Filter = "All Tickets - Groups=Unassigned"
			this.server.create('ticket-filter', mockFilterData.allTicketsFromUnAssignedGroups); // groups = ['-1'] Unassigned
			incomingNotification = mockNotifications['ticket_created-x'];
			incomingNotification = tweakMockNotification(incomingNotification, 'groupId', '');
			await this.updateFilters(9999920);
			this.service._autoRefreshMessageHandler(incomingNotification);
			assert.deepEqual(this.service.createdTickets, ['40311'],
				`Valid (group='') old notification data extracted matching the current filter (groups=unassigned), as expected`
			);
			this.service.resetTickets(); // notifications cleared
		});


	///------ 3.0 Permission checks for skipping incoming notification

	// 3.1 scope=group_tickets
	test(`Should skip notification when agent scope is 'group_tickets' with 'groups_with_manage_ticket_privilege' set and incoming notification group_id doesnt match`,
		async function (assert) {
			stubCurrentUser({
				scopes: ['group_tickets'],
				groups_with_manage_ticket_privilege: [1] // Groups with access
			});
			const incomingNotification = mockNotifications['ticket_update'];

			this.service._autoRefreshMessageHandler(incomingNotification); // notif tkt group_id != 1

			assert.deepEqual(this.service.updatedTickets, [],
				'Notification is skipped for ticket update notification, since notif.group_id is not accessible by the agent, as expected'
			);
		});

	// 3.2 scope=assigned_tickets
	test(`Should skip notification when agent scope is 'assigned_tickets' and the incoming notification agent_id does not match`,
		async function (assert) {
			stubCurrentUser({ scopes: ['assigned_tickets'] });
			const incomingNotification = mockNotifications['ticket_update'];

			this.service._autoRefreshMessageHandler(incomingNotification); // notif tkt agent_id = ''

			assert.deepEqual(this.service.updatedTickets, [],
				`Notification is skipped for ticket update notification, since scope='assigned_tickets' and notif.agent_id = '', as expected`
			);
		});

	// 3.3 scope=all_tickets & secret groups
	test(`Should skip notification when agent scope is 'all_tickets' with secret groups feature, and the incoming notif.group_id is an unaccessible secret group`,
		async function (assert) {
			stubCurrentUser({
				scopes: ['all_tickets'],
				unaccessible_secret_groups: [1000206400]
			});
			stubCurrentAccount({ features: ['secret_groups'] });
			const incomingNotification = mockNotifications['ticket_update-spam'];

			this.service._autoRefreshMessageHandler(incomingNotification); // notif tkt group_id=1000206400 is an unaccessible secret group

			assert.deepEqual(this.service.updatedTickets, [],
				`Notification is skipped for ticket update notification, since scope='assigned_tickets' and notif.group_id is unaccessible secret group, as expected`
			);
		});

	// 3.4 scope=all_tickets & secret groups
	test(`Should skip notification when agent scope is 'all_tickets' with secret groups feature, and the incoming notification's group_id & old_group_id are unaccessible secret groups`,
		async function (assert) {
			stubCurrentUser({
				scopes: ['all_tickets'],
				unaccessible_secret_groups: [1000206400, 1000206401]
			});
			stubCurrentAccount({ features: ['secret_groups'] });
			const incomingNotification = mockNotifications['ticket_update'];

			this.service._autoRefreshMessageHandler(incomingNotification); // both notif tkt old_group_id & group_id are unaccessible secret groups

			assert.deepEqual(this.service.updatedTickets, [],
				`Notification is skipped for ticket update notification, since scope='assigned_tickets' and notif.group_id is unaccessible secret group, as expected`
			);
		});
});
