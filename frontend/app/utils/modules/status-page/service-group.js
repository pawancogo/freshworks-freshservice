import { A } from '@ember/array';
import { set } from '@ember/object';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';

/**
 * Util to get all StatusServiceModel in ServiceComponentModel
 *
 * @label RECURSIVE
 * @param { ServiceComponentModel } model
 * @returns { Array<StatusServiceModel> } serviceCollection
 */
const getServices = (model, type = 'components') => {
	let serviceCollection = A([]);
	if (model.typeId === COMPONENT_TYPES.SERVICE) {
		serviceCollection.pushObject(model);
	} else {
		const components = model[type] || model;
		serviceCollection = components.reduce((acc, comp) => {
			const services = getServices(comp, type);
			services.length && acc.pushObjects(services);
			return acc;
		}, A([]));
	}
	return serviceCollection;
}

/**
 * Function to filter the Service components based on the validate callback
 * NOTE: If you are using this `filterServicesComponent`,
 * 				you must use `cleanUpImpactedComponent` to cleanup 'impactedComponents'
 *
 * @param { ServiceComponentModel } statusPageComponents
 * @param { String } type - Default: 'impactedComponents', PossibleValue: 'components'
 * @param { Function } validate - Like filter callback
 * @returns { ServiceComponentModel } service-components
 */

const filterServicesComponent = (statusPageComponents, validate) => {
	return statusPageComponents.filter(comp => {
		if (comp.typeId === COMPONENT_TYPES.SERVICE) {
			return validate(comp, statusPageComponents);
		} else {
			const impactedComps = filterServicesComponent(comp.components, validate);
			// Any child item exist then consider this group and set filtered child items
			impactedComps.length && set(comp, 'impactedComponents', impactedComps);
			return impactedComps.length;
		}
	});
}


const hasAnyServiceInComponents = (statusPageComponents, serviceIds) => {
	return statusPageComponents.find((comp) => {
		if(comp.typeId === COMPONENT_TYPES.SERVICE) {
			return serviceIds.includes(comp.settings.external_display_id);
		}
		return !!hasAnyServiceInComponents(comp.components, serviceIds);
	});
}

/**
 *	This util is used to cleanup the `impactedComponents` set to service-group model
 *
 * @param {ServiceComponentModel} statusPageComponents
 * @returns - Nothing
 */

const cleanUpImpactedComponent = (statusPageComponents) => {
	return statusPageComponents?.forEach(comp => {
		if (comp.typeId === COMPONENT_TYPES.GROUP) {
			cleanUpImpactedComponent(comp.impactedComponents);
			set(comp, 'impactedComponents', null);
		}
	});
}

export {
	getServices,
	filterServicesComponent,
	cleanUpImpactedComponent,
	hasAnyServiceInComponents
}
