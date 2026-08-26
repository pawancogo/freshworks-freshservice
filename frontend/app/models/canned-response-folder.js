import Model, { attr, hasMany, belongsTo } from '@ember-data/model';
import { array } from 'ember-data-model-fragments/attributes';

export default class CannedResponseFolder extends Model {
	@attr('string') name;
	@attr('string') type;
	@attr('number') responsesCount;
	@hasMany('canned-response') cannedResponses;

	@attr('number') workspaceId;
	@array() workspaceIds;
	@belongsTo('workspace', { async: false }) workspace;
	@hasMany('workspace', { async: false }) workspaces;
}
