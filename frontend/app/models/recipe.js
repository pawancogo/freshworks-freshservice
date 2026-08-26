import Model, { attr } from '@ember-data/model';

export default class Connection extends Model {
	@attr('string') name;
	@attr('string') description;
	@attr('boolean') running;
	@attr('number') recipeTemplateId;
	@attr('number') connectionId;
}
