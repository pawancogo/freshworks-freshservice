import Model, {  belongsTo } from '@ember-data/model';

export default class MigrateAgentGroupMappingModel extends Model {
	@belongsTo('group') sourceGroup;
	@belongsTo('group') targetGroup;
}
