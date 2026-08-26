import Model, { attr } from '@ember-data/model';

export default class ApplicationCategory extends Model {
	@attr('string') name;
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
}
