import ApplicationSerializer from './application';

export default class Category extends ApplicationSerializer {
    serialize(snapshot) {
		let json = super.serialize(...arguments);
		if (snapshot.modelName === 'category') {
			delete json.position;
		}
		return json;
	}
}
