import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return i + 1;
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	updated_at() {
		return faker.date.recent().toISOString();
	},

	executed_at() {
		return faker.date.recent().toISOString();
	},

	start_time() {
		return faker.date.past().toISOString();
	},

	timer_running: false,
	billable: false,
	time_spent: '01:00:00',

	note() {
		return faker.lorem.sentence();
	},

	custom_fields() {
		return {};
	},

	/************* TRAITS **************/

	withTimerRunning: trait({ timer_running: true }),
	asBillable: trait({ billable: true }),

	withTask: trait({
		afterCreate(timeEntry, server) {
			timeEntry.update({ task: server.create('task') });
			timeEntry.update({ task_id: timeEntry.task.id });
		},
	}),

	withAgent: trait({
		afterCreate(timeEntry, server) {
			const attrs = { id: 17, name: 'Test Agent' };
			timeEntry.update({ agent: server.create('agent', attrs) });
			timeEntry.update({ agent_id: timeEntry.agent.id });
		},
	}),

	withProblem: trait({
		afterCreate(timeEntry, server) {
			timeEntry.update({ problem: server.create('problem', { timeEntry }) });
			timeEntry.update({ problem_id: timeEntry.problem.id });
		},
	}),

	withTicket: trait({
		afterCreate(timeEntry, server) {
			const ticket = server.create('ticket');
			timeEntry.update({ ticket });
		},
	})
});
