import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";
const status = [1, 2, 3];
const EFFORT = [
	'1h',
	'2h 30m',
	'0h 30m',
	'2h 20m',
	'2h'
];
export default Factory.extend({
	id(i) {
		return i + 1;
	},

	human_display_id(i) {
		return `TSK-${i + 1}`;
	},

	taskable_human_display_id(i) {
		return `INC-${i + 1}`;
	},

	taskable_type(i) {
		return i || 'Helpdesk::Ticket'
	},

	owner_id(i) {
		return i + 2;
	},

	group_id(i) {
		return i + 1;
	},

	title() {
		return faker.lorem.sentence(10).slice(0, 10); // title sliced to avoid elipsis from lineclamp
	},

	due_date() {
		return faker.date.past().toISOString();
	},

	planned_start_date() {
		return faker.date.past().toISOString();
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	planned_end_date() {
		return faker.random.boolean() ? faker.date.past().toISOString() : null;
	},

	planned_effort() {
		return faker.random.boolean() ? faker.random.arrayElement(EFFORT) : null;
	},
	
	status() {
		return faker.random.arrayElement(status);
	},

	is_editable() {
		return true;
	},

	status_name() {
		return faker.random.word();
	},

	ola_paused: null,

	withTicketDisplayId: trait({
		taskable_display_id: 1
	}),

	withTicketTaskableType: trait({
		taskable_type: 'Helpdesk::Ticket'
	}),

	withProjectTask: trait({
		project_task: true
	}),

	withAgent: trait({
		afterCreate(task, server) {
			const agent = server.create('agent');
			task.update({ agent: { id: agent.id, name: agent.name } });
			task.update({ owner_id: task.agent.id });
		},
	}),
})
