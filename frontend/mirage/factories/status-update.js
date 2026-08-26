import { Factory, association, trait } from 'ember-cli-mirage';
import faker from 'faker';
import moment from 'moment';

export default Factory.extend({
	message() {
		return faker.lorem.sentence(10);
	},

	createdAt() {
		return moment().subtract(10, 'days').toISOString();
	},

	postedOn() {
		return this.createdAt;
	},


	updatedAt(){
		return moment(this.createdAt).add(5, 'days').toISOString();
	},

	afterCreate(statusUpdate) {
		if (!statusUpdate.user) {
			statusUpdate.update({
				user: association()
			})
		}
	},

	incidentUpdate: trait({
		incident: association()
	})
});
