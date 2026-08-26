import Model from '@ember-data/model';
import attr from 'ember-data/attr';

export default class IssueTypeModel extends Model {
	@attr('string') name;
	@attr('string') label;
	@attr('string') description;
	@attr('string') level;
}
