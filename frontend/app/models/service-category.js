import Model from '@ember-data/model';
import  { attr } from '@ember-data/model'

export default class ServiceCategoryModel extends Model {
	@attr('string') name;
	@attr('string') description;
	@attr('number') position;
	@attr({}, { readOnly: true }) hierarchy_info;
}
