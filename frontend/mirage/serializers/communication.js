import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	include() {
		return ['communicationChannels']
	},
	embed: true,
});