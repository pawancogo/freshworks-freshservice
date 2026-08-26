import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	include() {
		return ['rosters']
	},
	embed: true
});