import ApplicationSerializer from './application';

export default ApplicationSerializer.extend({
	include(request) {
		return request.params.id ? ['cloudFiles', 'attachments'] : [];
	},
	embed: true
});
