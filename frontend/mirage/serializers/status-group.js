import ApplicationSerializer from './application';

const include = ['components'];
const embed = true;

export default ApplicationSerializer.extend({
	include,
	embed,
});
