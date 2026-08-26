import { Factory } from "ember-cli-mirage";
import faker from 'faker';

export default Factory.extend({
	slack(){
		return {
			firstName() {
				return faker.name.firstName();
			},
			lastName() {
				return faker.name.lastName();
			},
			profileImageUrl() {
				return faker.image.avatar();
			},
			realmUserId() {
				return faker.random.uuid();
			},
			oauthUrl() {
				return faker.internet.url();
			},
			status: '1',
			role: '2',
			deleted: false,
			version: '3',
			oauthDone: true
		}
	},
	ms_teams(){
		return {
			status: '1',
			version: '4'
		}
	}
});
