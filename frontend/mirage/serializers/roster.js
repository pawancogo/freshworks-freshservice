import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	include() {
		return ['members']
	},
	embed: true
});