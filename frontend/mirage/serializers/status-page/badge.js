import ApplicationSerializer from '../application';

const include = ['logo'];
const modelsMap = {
	'status-page/badge': 'badge',
	'status-page/badges': 'badges'
}

export default ApplicationSerializer.extend({
	include,
	embed: true,
	keyForModel(modelName) {
		return modelsMap[modelName] ?? modelName;
  }
});
