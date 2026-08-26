import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

const EFFORT = [ '1h', '2h 30m', '0h 30m', '2h 20m', '2h'];

const getStatsForSla = (problem, closedStatus, pausedStatus) => {
	const dueBy = faker.date.future(1, problem.created_at).toISOString();
	return {
		due_by: dueBy,
		stats: {
			closed_at: closedStatus === 'late' ? faker.date.future(1, dueBy).toISOString() : faker.date.between(problem.created_at, dueBy).toISOString(),
			stopped_since: pausedStatus ? faker.date.past(1, dueBy).toISOString() : null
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

	subject() {
		return faker.lorem.words(3);
	},

	human_display_id(i) {
		return `PRB-${++i}`;
	},

	description() {
		return faker.lorem.sentence();
	},

	deleted() {
		return false;
	},

	ticket_subject() {
		return faker.lorem.sentence(10);
	},

	workspace_id() {
		return null;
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

	timer_active_agents() {
		return [];
	},

	due_by() {
		return faker.date.future().toISOString();
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	// TODO: Add other fields

	/************* TRAITS **************/
	// Usage 
	//   - this.server.create('problem', 'asDeleted'); --> creates 1 deleted problem

	asDeleted: trait({ deleted: true }),

	asCompleted: trait({
		summary_status: {
			'id': 3,
			'name': 'Closed'
		},
		status: 3,
		resolution_time_taken: faker.random.arrayElement(['2hrs', '3hrs', '4hrs', '5hrs', '6hrs']),
		status_name: 'Closed'
	}),

	withStats: trait({
		afterCreate(problem) {
			problem.update(getStatsForSla(problem, 'on-time', false));
		}
	}),

	withDepartmentAsSearch: trait({
		afterCreate(problem, server) {
			!problem.department && problem.update({
				department: server.create('department')
			})
			!problem.department_id && problem.update({
				department_id: problem.department.id
			}),
			!problem.department_name && problem.update({
				department_name: problem.department.name
			})
		}
	}),

	withStatsLate: trait({
		afterCreate(problem) {
			problem.update(getStatsForSla(problem, 'late', false));
		}
	}),

	withStatsPaused: trait({
		afterCreate(problem) {
			problem.update(getStatsForSla(problem, 'on-time', true));
		}
	}),

	// (it is never valid to create a problem without a requester)
	withRequester: trait({ 
		afterCreate(problem, server) {
			!problem.requester && problem.update({
				requester: server.create('requester')
			})
			!problem.requester_id && problem.update({
				requester_id: problem.requester.id
			})
		}
	})
})
