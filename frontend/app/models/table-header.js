import Model, { attr } from '@ember-data/model';

export default class TableHeaderModel extends Model {
	@attr('string') key;
	@attr('string') name;
	@attr('string') label;

	@attr('number') position;

	@attr('boolean') fixed;
	@attr('boolean') frozen;
	@attr('boolean') default;
	@attr('boolean') selected;
	@attr('boolean') isSortable;

	@attr() nested;
	@attr() include;
	@attr() date_only;//Need to correct this - Should be camelCased as per ember model(impacts in all table pages)
	@attr() field_type;//Need to correct this - Should be camelCased as per ember model(impacts in all table pages)
	@attr() sortKey;

	// Deprecation: EmberData's own implementation of `record.toJSON()` method, in favor of users implementing their own
	// https://deprecations.emberjs.com/ember-data/v3.x/#toc_record-toJSON
	toJSON(options) {
		return this.serialize(options);
	}
}
