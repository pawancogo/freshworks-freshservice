// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { alias } from '@ember/object/computed';
import Model, { attr, belongsTo, hasMany } from '@ember-data/model';
import { memberAction, serializeAndPush } from 'ember-api-actions';
import { fragment } from 'ember-data-model-fragments/attributes';
import { A } from '@ember/array';

export default class RequestedItemModel extends Model {
	@attr('number', { defaultValue: 1 }) quantity;
	@attr('number') fulfilledQuantity;
	@attr('number') itemId;
	@attr('number') ticketId;

	@attr('string', { readOnly: true }) cost;
	@attr('string', { readOnly: true }) remarks;

	@attr('boolean') fulfilled;
	@attr('boolean') isParent; //Base requested item of the SR
	@attr('boolean') documentFulfilled;
	@attr('boolean') esignDocument;

	@attr('boolean') isRestrictedDocument;
	@attr('number') esignAppId;
	@belongsTo('esign-app', { async: false }) esignProvider;

	@attr('number') availAsset;
	@attr('iso-date') fromDate;
	@attr('iso-date') toDate;

	@attr('string', { readOnly: true }) checklist_status;
	@attr('string', { readOnly: true }) checklist_id;

	@attr('auto-complete', {
		optionValuePath: 'id',
		optionLabelPath: 'name'
	}) locationId;

	@attr() location;

	@attr({}) stage;
	//Relation to service item - leaving unassociated since it is not required big time right now(to reduce model load)
	@attr('raw', {
		defaultValue() {
			return {}
		}
	}) item;

	@attr('string') itemId;

	@belongsTo('ticket', { async : false }) ticket;
	@alias('ticket') serviceRequest;

	@fragment('fragments/service-request/dynamic/custom-field-base', {
		polymorphic: true,
		typeKey: 'itemId'
	}) customFields;

	@alias('customFields') customField;

	edit = memberAction({
		path: 'edit',
		type: 'GET',
		after: serializeAndPush
	});
	@hasMany('attachment', { inverse: null }) attachments;
	@attr('raw', { defaultValue: () => A([]) }) cloudAttachments;
	@hasMany('cloudFile', { inverse: null }) cloudFiles;
}
