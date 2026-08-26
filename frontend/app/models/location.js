import Model, { attr, belongsTo } from "@ember-data/model";
export default class Location extends Model {
	@attr('string') name;
	@attr('string') locationPath;
	@attr('string') contactName;
	@attr('string') email;
	@attr('string') phone;
	@attr('number') parentLocationId;
	@attr('number') level;
	@attr() address;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
}

