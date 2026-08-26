import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	
	intent() {
		const intents = ['Request', 'Issue', 'Inquiry', 'Complaint', 'Change', 'Problem'];
		return faker.random.arrayElement(intents);
	},
	
	entities() {
		const entities = [
			'laptop', 'macbook', 'software installation', 'network connectivity', 
			'email access', 'password reset', 'printer setup', 'VPN connection',
			'database access', 'application error', 'system maintenance', 'user permissions',
			'hardware failure', 'backup restore', 'security update', 'performance issue'
		];
		return faker.random.arrayElement(entities);
	},
	
	created_at() {
		return faker.date.past().toISOString();
	},
	
	updated_at() {
		return faker.date.recent().toISOString();
	}
});