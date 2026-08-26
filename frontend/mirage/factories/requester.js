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
	fullName() {
		return this.name || `${this.first_name || ''} ${this.last_name || ''}`;
	},
	name() {
		return `${this.first_name || ''} ${this.last_name || ''}`;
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
		return faker.internet.avatar();
	},
	email() {
		return faker.internet.exampleEmail(this.first_name.toLowerCase(), this.last_name.toLowerCase());
	},
	address() {
		return faker.address.streetAddress(true);
	},
	background_information() {
		return faker.lorem.sentence();
	},
	job_title() {
		return faker.name.jobTitle();
	},
	primary_email() { return this.email; },
	mobile() { return faker.phone.phoneNumber('+91 ##### #####'); },
	phone() { return faker.phone.phoneNumber('044 #### ####'); },
	vip_user() { return false; },
	is_system() { return null; },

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
	asVipUser: trait({ vip_user: true }),
	withMarketplaceData: trait({
		helpdesk_agent() { return faker.name.fullName(); },
		description() { return faker.lorem.sentence(); },
		department_names() { return [faker.company.bsNoun(), faker.company.bsNoun()]; },
		location_name() { return faker.address.country(); }
	}),
	asSystem: trait({ is_system: 1 }),

	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},

	// tba other attrs
});