import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";
import moment from 'moment';

const EFFORT = [
	'1h',
	'2h 30m',
	'0h 30m',
	'2h 20m',
	'2h'
];

const STATUS = {
	1: 'Open',
	2: 'On Hold',
	3: 'In Progress',
	4: 'Incomplete',
	5: 'Completed'
}

const RELEASE_TYPE = {
	1: 'Minor',
	2: 'Standard',
	3: 'Major',
	4: 'Emergency'
}

const PRIORITY = {
	1: 'Low',
	2: 'Medium',
	3: 'High',
	4: 'Urgent'
}

export default Factory.extend({
	id(i) {
		return ++i;
	},

	display_id(i) {
		return ++i;
	},

	human_display_id(i) {
		return `REL-${i + 1}`;
	},

	subject() {
		return faker.lorem.words(3);
	},

	ticket_subject() {
		return faker.lorem.sentence(10);
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	updated_at() {
		return faker.date.past().toISOString();
	},

	// Present only when WLM flag is present
	planned_start_date() {
		return moment(faker.date.past()).format();
	},
	planned_end_date() {
		return faker.random.boolean() ? moment(faker.date.past()).format() : null;
	},
	planned_effort() {
		return faker.random.boolean() ? faker.random.arrayElement(EFFORT) : null;
	},

	// Use `withWorkStartAndEndDatesSet` trait to have these values set equivalent to planned start & end dates
	work_start_date: null,
	work_end_date: null,

	is_editable() {
		return faker.random.boolean();
	},

	agent_id: null,

	release_type: 1,
	release_type_name() {
		return RELEASE_TYPE[this.release_type];
	},

	priority: 1,
	priority_name() {
		return PRIORITY[this.priority];
	},

	status: 1,
	status_name() {
		return STATUS[this.status];
	},

	description() {
		return faker.lorem.sentence();
	},

	deleted() {
		return false;
	},

	requester_id() {
		return null;
	},

	workspace_id() {
		return null;
	},

	/************* TRAITS **************/
	// Usage
	//   - this.server.create('release', 'asDeleted'); --> creates 1 deleted release

	asDeleted: trait({ deleted: true }),

	withPlannedEndDate: trait({
		planned_end_date() {
			return moment(faker.date.future()).format();
		}
	}),

	withoutPlannedDates: trait({
		planned_start_date: null,
		planned_end_date: null,
		work_start_date: null,
		work_end_date: null,
	}),

	withWorkStartAndEndDates: trait({
		work_start_date() {
			return this.planned_start_date
		},
		work_end_date() {
			return this.planned_end_date;
		}
	}),
})
