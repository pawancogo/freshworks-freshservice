import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { alias } from 'macro-decorators';

export default class AdminStatusPageEditServicesInGroupComponent extends Component {
	@service store;
	@alias('args.model') model;

	@action
	saveService() {
		// TODO: add logic when add service is implemented in edit section
	}

	@action
	removeEntity(entity, group) {
		const removeIndex = entity.position - 1;
		const parent = group.components;
		parent.removeObject(entity);
		for (let i = removeIndex; i < parent.length; i++) {
			if (parent.objectAt(i).position) {
				parent.objectAt(i).position = parent.objectAt(i).position - 1;
			}
		}
	}
}
