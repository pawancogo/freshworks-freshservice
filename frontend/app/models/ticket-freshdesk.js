import Model, { attr, belongsTo, hasMany } from "@ember-data/model";
import { inject as service } from '@ember/service';
import { alias } from '@ember/object/computed';
import { INTEGRATED_RESOURCE_PROPERTIES } from 'freshservice/constants/tickets/details';

let _resolvedFieldsMap;
let _visibleFieldsLength = 1;

export default class TicketFreshdeskModel extends Model {
	@service intl;

	@attr('string') subject;
	@attr('string') agent;
	@attr() requester;
	@attr() meta;
	@attr() resolvedProperties;
	@attr() attachments;
	@attr('date') dueBy;
	
	@attr('date') createdAt;
	@alias('createdAt') updatedAt;

	@attr('string') description;
	@alias('description') body;

	@belongsTo('ticket', { async: false }) ticket;

	@attr('string') convVisibility;
	@hasMany('ticket-freshdesk-conversation', { async: false }) conversations;

	get resolvedFieldsMap() {
		if (!_resolvedFieldsMap) {
			_resolvedFieldsMap = this.meta.field_info.reduce((output, field) => {
				            let {name, label, displayed_to_customers} = field;
				            if (INTEGRATED_RESOURCE_PROPERTIES[name] && displayed_to_customers) {
				            	_visibleFieldsLength++;
				            }
				            return {...output, [name]: {label, displayed_to_customers}};
				        }, {});
			_resolvedFieldsMap['due_by'] = {label: this.intl.t('fs.common.due_by'), displayed_to_customers: true}
		}
		return _resolvedFieldsMap;
	}

	get hideDescription() {
		return !this.resolvedFieldsMap.description.displayed_to_customers;
	}

	get visibleFieldsLength() {
		return _visibleFieldsLength;
	}
}