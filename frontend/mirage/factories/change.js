import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

import { APPROVAL_KEY_BY_ID } from 'freshservice/constants/common/approvals';

const EFFORT = [
	'1h',
	'2h 30m',
	'0h 30m',
	'2h 20m',
	'2h'
];

const PRIORITY = { 1: 'Low', 2: 'Medium', 3: 'High', 4: 'Urgent' };
const APPROVAL_HASH = APPROVAL_KEY_BY_ID;
const SUMMARY_STATUS_HASH = {
	1: { id: 1, name: 'Open' },
	2: { id: 2, name: 'Planning' },
	3: { id: 3, name: 'Awaiting Approval' },
	4: { id: 4, name: 'Pending Release' },
	5: { id: 5, name: 'Pending Review' },
	6: { id: 6, name: 'Closed' }
}

const FINISHED_SUMMARY_STATUS_HASH = {
	'id': 6,
	'name': 'Closed'
}

/* 
change: changeServerObject
closeStatus: 'on_time' | 'late' | null,
pausedStatus: boolean, 
returns { due_by: string, stats: { closed_at: string, stopped_since: string } } 
*/
const getStatsInfoForSLA = (change, closeStatus, pausedStatus) => {
	const dueBy = faker.date.future(1, change.created_at).toISOString();

	let closedAt = null;
	const pausedAt = pausedStatus ? faker.date.past(1, dueBy).toISOString() : null;
	
	if(closeStatus === 'on_time') {
		closedAt = faker.date.between(change.created_at, dueBy).toISOString();
	} else if(closeStatus === 'late') {
		closedAt = faker.date.future(1, dueBy).toISOString();
	}

	return {
		due_by: dueBy,
		stats: {
			change_id: change.id,
			closed_at: closedAt,
			stopped_since: pausedAt
		}
	}
}

export default Factory.extend({
	id(i) {
		return ++i;
	},

	display_id(i) {
		return ++i;
	},

	human_display_id(i) {
		return `CHN-${++i}`;
	},

	ticket_subject() {
		return faker.lorem.sentence(10);
	},

	subject() {
		return faker.lorem.sentence(10);
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	updated_at() {
		return this.created_at;
	},

	due_by() {
		return null;
	},

	summary_status() {
		return SUMMARY_STATUS_HASH[this.status];
	},

	status: 1,

	status_name() {
		return SUMMARY_STATUS_HASH[this.status]?.name || faker.lorem.words();
	},

	priority: 1,

	priority_name() {
		return PRIORITY[this.priority];
	},

	approval_status() {
		return faker.random.arrayElement(Object.keys(APPROVAL_HASH));
	},

	description() {
		return faker.lorem.sentence();
	},

	description_text() {
		return this.description;
	},

	agent_id() {
		return null;
	},

	group_id() {
		return null;
	},

	associated_incident_count() {
		return null;
	},

	associated_problem_count() {
		return null;
	},

	impact: 1,

	risk: 1,

	change_type: 1,

	change_window_id: null,

	cab_meeting_ids() {
		return [];
	},

	department_id: null,

	category() {
		return null;
	},

	sub_category() {
		return null;
	},

	item_category() {
		return null;
	},

	deleted() {
		return false;
	},

	blackout_window() {
		return {};
	},

	workspace_id: 1,

	state_flow_id: null,

	state_traversal() {
		return [];
	},

	custom_fields() {
		return {};
	},

	planned_start_date() {
		return faker.date.past().toISOString();
	},

	planned_end_date() {
		return faker.random.boolean() ? faker.date.past().toISOString() : null;
	},

	planned_effort() {
		return faker.random.boolean() ? faker.random.arrayElement(EFFORT) : null;
	},

	/************* TRAITS **************/
	// Usage
	//   - this.server.create('change', 'asDeleted'); --> creates 1 deleted change

	asDeleted: trait({ deleted: true }),

	asCompleted: trait({
		summary_status: FINISHED_SUMMARY_STATUS_HASH,
		status: FINISHED_SUMMARY_STATUS_HASH.id,
		status_name: FINISHED_SUMMARY_STATUS_HASH.name,
		resolution_time_taken: '2hrs'
	}),

	// Define a trait for the member function
	withErrorAssociatedImpactedServices: trait({
		afterCreate(change) {
			change.associateImpactedServices = function () {
				return new Promise((reject) => {
					reject(new Response(500, {}, {}));
				});
			};
		},
	}),

	withRequester: trait({
		afterCreate(change, server) {
			if(!change.requester) {
				let newReq = server.create('requester');
				change.update({
					requester_id: newReq.id,
					requester: newReq
				});
			}
		}
	}),

	withReleaseInfo: trait({
		afterCreate(change, server) {
			if(!change.release) {
				let release = server.create('release');
				change.update({ release });
			}
		}
	}),

	withoutPlannedDates: trait({
		planned_start_date: null,
		planned_end_date: null 
	}),

	withoutPlannedStartDate: trait({
		planned_start_date: null, 
		planned_end_date: faker.date.future().toISOString() 
	}),

	withoutPlannedEndDate: trait({
		planned_start_date: faker.date.past().toISOString(),
		planned_end_date: null 
	}),

	withPlannedStartDate: trait({ 
		planned_start_date: faker.date.past().toISOString() 
	}),

	withPlannedEndDate: trait({ 
		afterCreate(change) {
			change.update({
				planned_end_date: ( change.planned_start_date ? faker.date.future(1, change.planned_start_date).toISOString() : null )
			})
		}
	}),

	withMaintenanceWindow: trait({
		afterCreate(change, server) {
			const newMaintenance = server.create('maintenance-window', 'withWindowStartEndDates')
			change.update({
				maintenance_window: newMaintenance,
				change_window_id: newMaintenance.id
			})
		}
	}),

	withScheduledMaintenance: trait({
		afterCreate(change, server) {
			const newMaintenance = server.create('maintenance-window', 'withWindowStartEndDates', 'withStatusPageRefId')
			change.update({
				maintenance_window: newMaintenance,
				change_window_id: newMaintenance.id
			})
		}
	}),

	// Be sure to call asCompleted trait before this if u want to set closed at value
	withDueByDetails: trait({
		afterCreate(change) {
			const closeStatus = (+change.status === +FINISHED_SUMMARY_STATUS_HASH.id) ? 'on_time' : null;
			change.update(getStatsInfoForSLA(change, closeStatus, null));
		}
	}),

	withPastDue: trait({
		afterCreate(change) {
			change.update(getStatsInfoForSLA(change, 'late', null));
		}
	}),

	withPausedDue: trait({
		afterCreate(change) {
			change.update(getStatsInfoForSLA(change, null, true));
		}
	})
});
