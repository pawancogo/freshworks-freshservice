import { Factory } from "ember-cli-mirage";
import faker from 'faker';

export default Factory.extend({
	id() { 
		return faker.random.number(); 
	},
	realmChannelName() {
		 return faker.company.companyName(); 
	},
	realmChannelId() { 
		return faker.random.uuid(); 
	},
	type() {
		 return faker.random.arrayElement(['PUBLIC', 'PRIVATE']); 
	},
	channelName() {
		 return faker.company.bsNoun(); 
	},
	channelId() {
		 return faker.random.uuid(); 
	},
	workspaceId() {
		 return faker.random.uuid(); 
	},
	isArchived: false,
	isWhitelisted: false,
});