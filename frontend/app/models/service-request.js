import Model from '@ember-data/model';
import attr from 'ember-data/attr';

import { hasMany, belongsTo } from 'ember-data/relationships';
import { alias } from '@ember/object/computed';
import { fragment, fragmentArray } from 'ember-data-model-fragments/attributes';
import { A } from '@ember/array';

import { SR_FIELD_TRANSFORM_CONFIG } from 'freshservice/constants/fields';

export default class ServiceRequest extends Model {
	@attr('auto-complete', SR_FIELD_TRANSFORM_CONFIG) email;
	@attr('auto-complete', { ...SR_FIELD_TRANSFORM_CONFIG, multiple: true }) ccEmails;
	@attr('auto-complete', SR_FIELD_TRANSFORM_CONFIG) requestedFor;

	@attr('string') subject;
	@attr('string') description;
	@attr('string') humanDisplayId;
	@attr('string') state;

	@attr('iso-date') fromDate;
	@attr('iso-date') toDate;
	@attr('date', { readOnly: true }) dueBy;
	@attr('date', { readOnly: true }) createdAt;

	@attr('number') itemId;
	@attr('number') workspaceId;

	@attr('auto-complete', {
		optionValuePath: 'id',
		optionLabelPath: 'name'
	}) locationId;

	@attr('number') availAsset;
	@attr('number', { defaultValue: 1 }) quantity;

	@attr('boolean', { defaultValue: false }) showRequestFor;
	@attr('boolean') deleted;
	@attr('boolean') spam;

	@hasMany('attachment', { inverse: null }) attachments;
	@belongsTo('workspace', { async: false }) workspace;

	@attr() status;
	@attr() requester;
	@attr() priority;

	@attr({ defaultValue() {
		return A([])
	}}) cloudAttachments;

	@fragment('fragments/service-request/dynamic/custom-field-base', { 
		polymorphic: true,
		typeKey: 'itemId'
	}) customFields;

	@alias('customFields') customField;

	@fragmentArray('fragments/service-request/child-item') childItems;
}
