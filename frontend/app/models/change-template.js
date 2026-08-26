import Model, { attr, belongsTo } from '@ember-data/model';

export default class ChangeTemplateModel extends Model {
	@attr('string') name;
	@attr('string') type;
	@belongsTo('change', { async: false }) templateData;

	@attr('number') workspaceId;
 	@belongsTo('workspace', { async: false }) workspace;
}
