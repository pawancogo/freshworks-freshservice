import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const generateOptionValue = (statusMaintenanceNotification) => {
	if (statusMaintenanceNotification.trigger === 2) {
		return faker.random.arrayElement([1440, 60]);
	}
	return null;
};

export default Factory.extend({
	trigger() {
		return faker.random.number({ min: 1, max: 3 });
	},

	afterCreate(statusMaintenanceNotification) {
		statusMaintenanceNotification.update({
			options: generateOptionValue(statusMaintenanceNotification),
		});
	},
});
