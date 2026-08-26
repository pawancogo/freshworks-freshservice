import Model, { attr, hasMany } from '@ember-data/model';

export default class Survey extends Model {
	@attr('string') name;
	@attr('string') desc;
	@attr('string') state;
	@attr('string') apiName;
	@attr('string') workspaceId;

	@hasMany('survey-trigger') triggers;
}
