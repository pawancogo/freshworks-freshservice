import DS from 'ember-data';
import Copyable from 'ember-data-copyable';
import { memberAction, collectionAction } from 'ember-api-actions';
import { get, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { fragmentArray } from 'ember-data-model-fragments/attributes';
import { PO_ID_PREFIX } from 'freshservice/constants/purchase-orders/list';
import { STATUSCODES, STATUSACTIONS } from 'freshservice/constants/purchase-orders/details';
import { NEW_PURCHASE_ITEM } from 'freshservice/constants/purchase-orders/new';
import { underscore } from "@ember/string";
import { A } from '@ember/array';

const {
	Model,
	attr,
	belongsTo
} = DS;

export default Model.extend(Copyable, {
	intl: service(),
	name: attr('string'),
	poNumber: attr('string'),
	approvals:attr(),
	vendorId: attr('number'),
	departmentId: attr('number'),
	department:belongsTo('department'),
	createdBy: belongsTo('user', { async: true }),
	shippingAddress: attr('string'),
	billingSameAsShipping: attr('boolean'),
	expectedDeliveryDate: attr('iso-date'),
	billingAddress: attr('string'),
	status: attr('number'),
	workspaceId: attr('number'),
	workspace: belongsTo('workspace'),
	customField: attr('raw', {
		defaultValue() {
			return {};
		}
	}),
	//TODO: Remove this after fixing making model dirty on change of customField object.
	// Needed to be removed while cloning the po
	hasDirtyAttributes: attr('boolean', { defaultValue: true }),
	shippingCost: attr('number', { defaultValue: 0 }),
	discountPercentage: attr('number', { defaultValue: 0 }),
	taxPercentage: attr('number', { defaultValue: 0 }),
	purchaseItems: fragmentArray('fragments/purchase-items', {
		defaultValue: [NEW_PURCHASE_ITEM]
	}),
	termsAndConditions: attr('string'),
	vendorDetails: attr('string'),
	createdAt: attr('string'),
	updatedAt: attr('string'),
	vendor: belongsTo('vendor', { async: true }),
	customFields: attr(),
	totalCost: attr('number'),
	poCurrency: belongsTo('currency'),
	//Decoupling conv rate to avoid reset of conv rate to base one if user changes it intentionally.
	poConversionRate: attr('number',{ defaultValue: 1}),
	currencyCountry: attr('string'),
	currencySeparator: attr('string'),
	allowedActions: attr(),
	allowedStatus: attr(),
	// eslint-disable-next-line ember/avoid-leaking-state-in-ember-objects
	copyableOptions: {
	},
	cloudAttachments: attr('raw', {
		defaultValue() {
			return A([])
		}
	}),
	attachements: attr('raw', {
		defaultValue() {
			return A([])
		}
	}),
	cloudFiles: attr('raw', {
		defaultValue() {
			return A([])
		}
	}),
	poStatus: computed('status', function () {
		if (get(this, 'status')) {
			return this.get('intl').t(STATUSCODES[get(this, 'status')].value);
		} else {
			return null;
		}
	}),
	isStatusUpdate: attr('boolean'),
	statusActions: computed('allowedActions', function () {
		let actions = get(this, 'allowedActions');
		let updatedActions = {};
		if(actions && actions.length>0){
			STATUSACTIONS.map((item) => {
				if (actions.includes(underscore(item))) {
					updatedActions[item] = true
				}
				else {
					updatedActions[item] = false
				}
			})
		}
		else{
			STATUSACTIONS.map((item) => {
				updatedActions[item] = true
			})
		}
		return updatedActions;
	}),
	getAllAttachments: memberAction({
    path: 'purchase_order_attachments',
    type: 'get',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }

	}),
	displayId: computed('id', function () {
		let value = get(this, 'id');
		return PO_ID_PREFIX + value;
	}),
	savedCustomFields: attr(),

	getAllApprovals: memberAction({
    path: 'approvals',
    type: 'get',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }

	}),
	requestApproval: memberAction({
    path: 'send_for_approval',
    type: 'patch',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }
	}),
	linkAttachments: memberAction({
    path: 'attach',
    type: 'post',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
	}
	}),
	getAssosiatedSRTickets: memberAction({
	path: 'tickets',
	type: 'get',
	urlType: 'findRecord',
	before(attributes) {
		return attributes;
	}
	}),
	getReceivedProducts: memberAction({
		path: 'assets_summary',
		type: 'get',
		urlType: 'findRecord',
		before(attributes) {
			return attributes;
		}
	}),
	getReceivedAssets: memberAction({
		path: 'assets',
		type: 'get',
		urlType: 'findRecord',
		before(attributes) {
			return attributes;
		}
	}),
	receiveItems: memberAction({
    path: 'receive',
    type: 'patch',
    urlType: 'findRecord',
    before(attributes) {
      return attributes;
    }
	}),

	assosiateSRTickets: memberAction({
		path: 'tickets',
		type: 'POST',
		urlType: 'findRecord',
		before(attributes) {
			return attributes;
		}
	}),

	addHardwareAssets: memberAction({
		path: 'add_assets?type=hardware',
		type: 'POST',
		urlType: 'findRecord'
	}),

	addConsumableAssets: memberAction({
		path: 'add_assets?type=consumable',
		type: 'POST',
		urlType: 'findRecord'
	}),

	getProducts: memberAction({
		path: 'products',
		type: 'GET',
		urlType: 'findRecord'
	}),

	changeStatus: collectionAction({
		path: 'status',
		type: 'POST',
		urlType: 'findAll'
	})
});
