import { Factory } from "ember-cli-mirage";
import faker from 'faker';

export default Factory.extend({
	id() { 
		return faker.random.uuid(); 
	},
	name() { 
		return faker.company.companyName(); 
	}
});