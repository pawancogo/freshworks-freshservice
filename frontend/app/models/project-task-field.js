import attr from 'ember-data/attr';
import Model from '@ember-data/model';

export default class ProjectTaskFieldModel extends Model {
	@attr('string') name;
	@attr('string') label;
	@attr('string') type;
	@attr('boolean') required;
	@attr('boolean') editable;
	@attr('boolean') default;
	@attr([]) choices;
}
