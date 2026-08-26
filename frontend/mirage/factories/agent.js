import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

// (model's actual attrs are underscore-cased and simple getters & traits are camel-cased)
export default Factory.extend({
	id(i) {
		return ++i;
	},
	first_name() {
		return faker.name.firstName();
	},
	last_name() {
		return faker.name.lastName();
	},
	name() { // Gets extended from models/user.js in the actual models/agent.js
		return `${this.first_name || ''} ${this.last_name || ''}`;
	},
	fullName() {
		return this.name || `${this.first_name || ''} ${this.last_name || ''}`;
	},
	displayName() {
		let displayName = this.fullName;
		if (this.deleted) {
			if (this.forgotten) {
				// Forgotten user case (do nothing here, as the name is already updated to `Forgotten user` at BE level)
			} else {
				displayName += ` (${this.intl.t('fs.common.deactivated')})`;
			}
		}
		return displayName;
	},
	active() { return true; },
	deleted() { return false; },
	forgotten() { return false; },
	avatar_url() {
		return null;
	},
	email() {
		return faker.internet.exampleEmail(this.first_name.toLowerCase(), this.last_name.toLowerCase());
	},
	details: trait({
		afterCreate(agent) {
			agent.update({
				details: `${agent.fullName} <${agent.email}>`
			});
		}
	}),
	address() {
		return faker.address.streetAddress(true);
	},
	background_information() {
		return faker.lorem.sentence();
	},
	job_title() {
		return faker.name.jobTitle();
	},
	business_agent(value) {
		return value || false;
	},
	skill_count() {
		return faker.random.number({ min: 0, max: 5 });
	},
	primary_email() { return this.email; },
	mobile() { return faker.phone.phoneNumber('+91 ##### #####'); },
	phone() { return faker.phone.phoneNumber('044 #### ####'); },
	has_logged_in() { return true; },
	available() {  return true; },
	occasional() {  return false; },
	is_assumed_user() {  return false; },

	// Traits
	withDepartment: trait({
		afterCreate(agent, server) {
			!agent.department && agent.update({ department: server.create('department', { name: 'Test Department' }) });
		}
	}),
	withLocation: trait({
		afterCreate(agent, server) {
			!agent.location && agent.update({ location: server.create('location', { name: 'Test Location' }) });
		}
	}),
	unavailable: trait({ available: false }),
	asOccasional: trait({ occasional: true }),

	// Assignment policy preview traits
	withSkills: trait({
		skill() {
			return {
				proficiency: faker.random.number({ min: 1, max: 3 })
			};
		}
	}),

	withLoadBandwidth: trait({
		limit() {
			return faker.random.number({ min: 50, max: 100 });
		},
		available_bandwidth() {
			// Available bandwidth should be between 0 and limit
			const limit = this.limit || 100;
			return faker.random.number({ min: 0, max: limit });
		}
	}),

	withWorkSchedule: trait({
		afterCreate(agent, server) {
			const workSchedule = server.create('work-schedule');
			agent.update({ 
				work_schedule: {
					id: workSchedule.id,
					name: workSchedule.name
				},
				work_schedule_id: workSchedule.id
			});
		}
	}),

	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},

	workload_configs() {
		return [{
			load_limit: faker.random.number({ min: 1, max: 100 }),
			module_name: "ticket"
		}];
	},

	work_schedule_id() {
		return faker.random.number();
	}
	// tba other attrs
});
