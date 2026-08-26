import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

import { COMPONENT_TYPE_NAMES } from 'freshservice/constants/admin/status-page/common';

export default class ServiceComponentSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	attrs = {
		components: {
			serialize: 'records',
			deserialize: 'records'
		}
	}

	normalizeResponse(store, primaryModelClass, payload) {
		const { service_component, service_components } = payload;
		if (service_component) {
			this.setComponentType([service_component]);
		} else if (service_components) {
			this.setComponentType(service_components);
		}
		return super.normalizeResponse(...arguments);
	}

	/**
	 * To implement polymorphism changing type(numbers) to Model names(status-service or status-group).
	 *
	 * @param {*} components - Array of Components - Group or Service
	 */
	setComponentType(components=[]) {
		components.forEach((component) => {
			const componentTypeObj = COMPONENT_TYPE_NAMES.find(({ type }) => +type === component.type);
			component.type_id = componentTypeObj.type;
			component.type = componentTypeObj.modelName;
			this.setComponentType(component.components);
		});
	}

	serializeAttribute(/** arguments */) {
		  super.serializeAttribute(...arguments, true);
	}

	serialize(){
		let component = super.serialize(...arguments);
		component.id = Number.parseInt(component.id);
		component.type = component.type_id;
		delete component.type_id;
		delete component.status;
		return component;
	}

}
