import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class RequestForSomeone extends Component {
	@service store;
	@service marketplaceAdapter;
	serviceRequest = null;

	constructor() {
		super(...arguments);
		this.serviceRequest = this.store.peekAll('service-request').filterBy('id', null).lastObject;
	}

	/* 
		Resetting the value of the requested for field
	 */
	onUpdate(model, property, value) {
		model.set(property, value);
		if(!value)
			model.set('requestedFor', undefined);
	}

	get hideRequestForSomeone(){
		return this.marketplaceAdapter.interfaceFormProperties.newSR["reqForSomeone-hidden"];
	}

	get editRequestForSomeone(){
		return this.marketplaceAdapter.interfaceFormProperties.newSR["reqForSomeone-editable"];
	}

	get showRequestForField() {
		return this.serviceRequest.showRequestFor && !this.hideRequestForSomeone;
	}
}
