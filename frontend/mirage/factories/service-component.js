import { Factory } from 'ember-cli-mirage';
import faker from 'faker';
import { SERVICE_STATUS_NAMES } from 'freshservice/constants/admin/status-page/common';

export default Factory.extend({
	name() {
		return faker.company.companyName() + ' Service';
	},
	status() {
		return SERVICE_STATUS_NAMES.OPERATIONAL;
	},
	position(i) {
		return ++i;
	},
});
