import Model, { attr } from '@ember-data/model';

export default class ChangeLifecycleModel extends Model {
	@attr([]) conditionData;
	@attr('string') description;
	@attr('string') name;
	@attr([])	stateList;
	@attr({}) stateProperties;
	@attr('number') status;
	@attr({}) transitions;
}