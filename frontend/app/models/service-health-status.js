import Model, { attr } from '@ember-data/model';

export default class ServiceHealthStatusModel extends Model {
	@attr('string') name;
	@attr('string') label;
	@attr('number') rank;
}
