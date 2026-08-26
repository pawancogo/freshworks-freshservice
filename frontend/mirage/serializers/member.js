import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	include() {
		return ['user']
	},
	embed: true
});