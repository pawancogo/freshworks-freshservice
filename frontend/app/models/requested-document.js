import Model, { attr, belongsTo } from '@ember-data/model';

export default class RequestedDocument extends Model {
	@attr('string') name;
	@attr('string') status;
	@attr('date') lastModifiedAt;
	@attr('boolean') deleted;
	@attr('number') requestedItemId;

	@belongsTo('attachment', { async: false }) attachment;
}

