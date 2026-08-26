import ApplicationSerializer from './application';
import DS from 'ember-data';
import { getOwner } from '@ember/application';
import { get } from '@ember/object';
import {inject as service} from '@ember/service';

import TimeUtil from 'freshservice/utils/time-util';

//TODO: Check for rename of param custom_fields to custom_field in API
export default ApplicationSerializer.extend(DS.EmbeddedRecordsMixin,{
	moment: service(),
	attrs: {
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		},
		cloudFiles: {
			deserialize: 'records'
		},
		cloudAttachments: {
			serialize: 'records'
		},
		poCurrency: {
			serialize: 'records',
			deserialize: 'records'
		}
	},
	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if (payload.purchase_order) {
			payload.purchase_order['custom_field'] = payload.purchase_order['custom_fields']
			payload.purchase_order['po_currency'] = payload.purchase_order['currency']
			payload.purchase_order['po_conversion_rate'] = payload.purchase_order['currency'].conversion_rate;
			payload.purchase_order['currency_country'] = payload.purchase_order['currency'].currency_country;
			payload.purchase_order['currency_separator'] = payload.purchase_order['currency'].separator;
			let poItems = payload.purchase_order['purchase_items'];
			poItems.forEach((val) => val['_id'] = val['id']);
		}
		if(payload.purchase_order){
			if(payload.meta){
				payload.purchase_order['allowed_actions']=payload.meta['actions'];
				payload.purchase_order['allowed_status']=payload.meta['next_eligible'];
			}
			payload.purchase_order.saved_custom_fields = {};
			Object.assign(payload.purchase_order.saved_custom_fields,payload.purchase_order.custom_fields)
		}

		return this._super(store, ModelClass, payload, id, requestName);
	},
	//TODO: Need a robust dirty tracking mechanism for relationships and fragments.
	serialize(snapshot) {
		let json = this._super(...arguments);

		if(snapshot.attr('isStatusUpdate')){
			//We dont need to send these values in status update.
			delete json.is_status_update;
			delete json.po_currency;
			delete json.custom_field;
			delete json.approvals;
			delete json.cloud_files;
			delete json.allowed_actions;
			delete json.billing_address;
			return json;
		}
		
		if(!snapshot.attr('billingSameAsShipping') && snapshot.attr('billingAddress')) {
			//Fix for: On Editing the Po with billingSameAsShipping checkbox checked.
			//When user unchecks billingSameAsShipping checkbox and types in the same billingAddress text as shippingAddress
			//that value will not be sent in request body since it fails the dirty check.
		    json.billing_address = snapshot.attr('billingAddress');
		}

		json.purchase_items = snapshot.attr('purchaseItems').map(function (itemSnapshot) {
			let purchaseItem = itemSnapshot.attributes()
			purchaseItem.cost = parseFloat(purchaseItem.cost);
			purchaseItem.quantity = parseFloat(purchaseItem.quantity)
			purchaseItem.tax_percentage = parseFloat(purchaseItem.tax_percentage)
			//Do not save the total cost it is persisted in model for calculation.
			if(!purchaseItem.item_id){
				delete purchaseItem.item_id;
			}
			//In order to send purchase order item id to update po. related to po central push
			if (purchaseItem._id) {
				purchaseItem.id = purchaseItem._id;
			}
			delete purchaseItem._id;
			delete purchaseItem.received;
			delete purchaseItem.currentReceived;

			return purchaseItem;
		});
		if (json.po_currency.id){
			json.currency_code=json.po_currency.id
			//Picking from snapshot to avoid null error when user does not change this.
			json.conversion_rate= parseFloat(snapshot.attr('poConversionRate'));
		}

		if(json?.expected_delivery_date) {
			json.expected_delivery_date = TimeUtil.getDateOnly(json.expected_delivery_date, get(this, 'moment'));
		}

		delete json.custom_field;
		delete json.total_cost;
		delete json.po_currency;
		delete json.po_conversion_rate;
		delete json.is_status_update;
		delete json.cloud_files;
		delete json.currency_separator;
		delete json.approvals;

		let _customFields = snapshot._attributes.customField;
		let _savedCustomFields = snapshot._attributes.savedCustomFields;
		let _isNewRecord = snapshot.record.isNew;
		this.prepareCustomFieldsData(json, _customFields || {}, _savedCustomFields || {}, _isNewRecord)
		return json;
	},

	prepareCustomFieldsData(requestJson, currentData, savedData = {}, isNewRecord) {
		let customFieldsArray = get(this, 'store').peekAll('purchaseOrderField').filterBy('custom', true);
		let custom_fields = {};
		customFieldsArray.forEach(customField=>{
			let fieldName=get(customField, 'name')
			let fieldType=get (customField, 'domType')
			if (isNewRecord) {
				if (currentData[fieldName]) {
					let serializedValue= this.serializeValueByType(currentData[fieldName],fieldType)
					custom_fields[fieldName] = serializedValue;
				}
			}
			else {
				if (currentData[fieldName] !== savedData[fieldName]) {
					let serializedValue= this.serializeValueByType(currentData[fieldName],fieldType)
					custom_fields[fieldName] = serializedValue;
				}
			}
		})
		requestJson.custom_fields = custom_fields;
	},

	serializeValueByType(value,type){
		if  (type==='number'){
			let transformInstance = getOwner(this).lookup('transform:number');
			return transformInstance.serialize(value);
		}
		if (type==='url'){
			if(value && value.length>0){
				return value
			}
			else {
				return null;
			}
		}
		if(type ==='date' && !value){
			return null;
		}

		if (type === 'dropdown_blank' && value) {
			return parseInt(value); //API takes integer for dropdown ids to save
		}
		return value;
	}
});
