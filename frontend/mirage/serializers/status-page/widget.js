import ApplicationSerializer from '../application';

const include = ['logo'];
const modelsMap = {
	'status-page/widget': 'widget',
	'status-page/widgets': 'widgets'
}

export default ApplicationSerializer.extend({
	include,
	embed: true,
	keyForModel(modelName) {
		return modelsMap[modelName] ?? modelName;
  }
});
