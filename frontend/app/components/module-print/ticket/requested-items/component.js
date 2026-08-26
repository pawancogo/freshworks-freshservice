import Component from '@glimmer/component';

import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { ITEM_TYPE_MAPPING_KEY_BY_VALUE, SR_REQUESTED_ITEM_SHOW_URL } from 'freshservice/constants/service-requests/common';
import { schedule } from '@ember/runloop';

export default class ModulePrintRequestedItemsComponent extends Component {

	@service store;
	@service flashMessages;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service fetch;

	@tracked requestedItems = null;
	@tracked requestedItemsCount = 0;
	@tracked reqItemFields = [];

	loanerId = ITEM_TYPE_MAPPING_KEY_BY_VALUE['LOANER'];

	get serviceRequest() {
		return this.args.model;
	}

	constructor() {
		super(...arguments);
		this.loadRequestedItemsList.perform();
	}
	
	@(task(function* () {
		let params = {
		  ticket_id: this.serviceRequest.id,
		};
		let requestedItems = yield this.store.query('requested-item', params);
		this.requestedItems = requestedItems.toArray();
		this.requestedItemsCount = this.requestedItems.length;
		this.loadReqItemMoreInfo.perform().then(()=>{
			schedule('afterRender', () => { this.args.setDependencyAsLoaded('requestedItems'); });
		});

	}).drop()) loadRequestedItemsList;



	@(task(function* () {
		// TO DO: Need to optimize the api to get all requested items data in single api, instead of hitting it for each item.
		const requestedItemsInfo = this.requestedItems.map(item => {
			let requestedItemsShowUrl = this.intl.formatMessage(SR_REQUESTED_ITEM_SHOW_URL, {srId: this.serviceRequest.id, reqItemId: item.id});
			return this.fetch.request(`${requestedItemsShowUrl}?view=more_info`, { method: 'GET' });
		});
		const itemsInfo = yield Promise.all(requestedItemsInfo);
		itemsInfo.forEach((item, i)=>{
			this.excludeBRHiddenFields(item);
			this.createFieldsObj(item.requested_item, this.requestedItems[i]);
		});

	}).drop()) loadReqItemMoreInfo;

	excludeBRHiddenFields(item) {
		let hiddenItemFields = item.business_rules?.hidden_req_item_fields
			? item.business_rules.hidden_req_item_fields[item.requested_item.id]
			: null;

		if (this.currentAccount.hasFeature('business_rules') && hiddenItemFields) {
			hiddenItemFields.forEach((fieldName) => delete item.requested_item.custom_fields[fieldName]);
		}
	}

	//This method will be used to flat the fields which are nested inside nested or dynamic section field
	flatFields(reqItemFields, itemFields, fieldValues) {
		for(let field of reqItemFields) {
			itemFields.push(field);
			// Do not show section/nested field, if parent field value is not present
			if(!fieldValues[field.name]) continue;
			if(field.field_type === "nested_field") {
				for(let nField of field.nested_fields) {
					itemFields.push(nField);
					// Skip showing Item field, if Sub-Category field value is not present
					if(!fieldValues[nField.name]) break;
				}
			} else if(field.sections && field.sections.length) {
				// Show only respective section fields of dynamic section field
				let dySection = field.sections.find(section => section.name === fieldValues[field.name]);
				// Check whether the choice has dynamic section
				if(dySection?.fields?.length) {
					this.flatFields(dySection.fields, itemFields, fieldValues);
				}
			}
		}
	}

	createFieldsObj(reqItemFields, reqItem) {
		let itemFields = [];
		this.flatFields(reqItemFields.item.custom_fields, itemFields, reqItemFields.custom_fields);
		this.reqItemFields.push({
			fields: itemFields,
			fieldValues: reqItemFields.custom_fields,
			details: reqItemFields,
			reqItem: reqItem
		});
	}

}
