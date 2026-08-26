import Model, { hasMany, belongsTo, attr } from '@ember-data/model';

export default class MigrateAgentWorkspaceMappingModel extends Model {

	@attr('date', { readOnly: true }) updatedAt;

	@belongsTo('workspace') sourceWorkspace;
	@belongsTo('workspace') targetWorkspace;

	@hasMany('migrate-agent-group-mapping', { async: false }) groupMappings;
}
