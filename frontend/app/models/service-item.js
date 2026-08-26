import Model, { hasMany } from '@ember-data/model';
import attr from 'ember-data/attr';
import { memberAction } from 'ember-api-actions';
import { ITEM_TYPE_MAPPING_KEY_BY_VALUE } from 'freshservice/constants/service-requests/common';

export default class ServiceItemModel extends Model {
	@attr('number') displayId;
	@attr('number', {readOnly: true}) formId;
	@attr('number') itemType;
	@attr('number') ciTypeId;
	@attr('number') productId;
	@attr('number') workspaceId;

	@attr('boolean') costVisibility;
	@attr('boolean') allowQuantity;
	@attr('boolean') deliveryTimeVisibility;
	@attr('boolean') allowAttachments;
	@attr('boolean') isBundle;
	@attr('boolean') mandatory;
	@attr('boolean') attachmentMandatory;
	@attr('boolean') createChild;

	@attr('string') name;
	@attr('string') shortDescription;
	@attr('string') description;
	@attr('string') deliveryTime;
	@attr('string') cost;
	@attr('string',	{readOnly: true}) categoryName;

	@attr() iconDetail;
	@attr() locations;
	@attr() requestedForMapAttr;

	// Note: Fragment Array is not needed currently. But would be needed for Item Config Page in Admin
	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) customFields;

	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) configs;

	@hasMany('service-item') childItems;

	getChildItems = memberAction({
		path: 'additional-items',
		type: 'get',
		urlType: 'findRecord',
		after(attributes) {
			return attributes;
		}
	});

	checkSlotAvailability = memberAction({
		'path': 'availability',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	get isLoaner() {
		return this.itemType === ITEM_TYPE_MAPPING_KEY_BY_VALUE['LOANER'];
	}

	get isSoftware() {
		return this.itemType === ITEM_TYPE_MAPPING_KEY_BY_VALUE['SOFTWARE'];
	}
	
	get willCreateChild() {
		return this.isBundle && this.createChild;
	}

}
