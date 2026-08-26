import Model, { attr, belongsTo } from '@ember-data/model';

export default class ScenarioAutomation extends Model {
	@attr('string') name;
	@attr('string') description;
	@attr('string') visibility;
	@attr() actionData;

	@attr('number') workspaceId;
	@belongsTo('workspace', { async: true }) workspace;

	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
}
