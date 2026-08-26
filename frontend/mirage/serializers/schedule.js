import ApplicationSerializer from './application';
import faker from 'faker';

export default ApplicationSerializer.extend({
	include: function (request) {
		if (request.params.id) {
			return ['shifts'];
		} else {
			return [];
		}
	},
	embed: true,
	serialize(object, request) {
		let json = ApplicationSerializer.prototype.serialize.apply(this, arguments);
		if (request.params.id) {
			json.schedule.shifts.forEach((shift) => {
				shift.rosters.forEach((roster) => {
					roster.members.forEach((member) => {
						member.user.product_user_id = faker.random.number();
					});
				});
			});
		}
		return json;
	},
});
