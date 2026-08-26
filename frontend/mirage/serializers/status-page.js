import ApplicationSerializer from './application';

const includeAttrs = ['logo', 'favicon', 'emailConfig'];
const embed = true;

export default ApplicationSerializer.extend({
	include: function(request) {
		if(request.method === 'GET' && request.params.id) {
			return includeAttrs;
		}
		return [];
	},
	serialize() {
		const json = ApplicationSerializer.prototype.serialize.apply(this, arguments);
		const emailConfig = json.status_page?.email_config;
		if(!emailConfig) {
			return json;
		}
		json.status_page.email_config = {
			id: emailConfig.id,
			from_email: emailConfig.reply_email,
		};
		return json;
	},
	embed,
});
