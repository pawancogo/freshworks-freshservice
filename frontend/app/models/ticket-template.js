import Model, { attr, belongsTo } from '@ember-data/model';

export default class TicketTemplateModel extends Model {
	@attr('string') name;
	@attr('string') type;
	@belongsTo('ticket', { async: false }) templateData;

	@attr('number') workspaceId;
 	@belongsTo('workspace', { async: false }) workspace;
}
