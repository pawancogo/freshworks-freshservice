import ApplicationSerializer from './application';

export default class ConfigSetSerializer extends ApplicationSerializer {

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		if(snapshot.id){
			delete json['target_instance_id'];
			delete json['target_workspace_id'];
		}
		else{
			if(snapshot.attr('targetInstanceId')?.id){
				json['target_instance_id'] = +snapshot.attr('targetInstanceId').id;
			}

			if(snapshot.attr('targetWorkspaceId')){
				json['target_workspace_id'] = +snapshot.attr('targetWorkspaceId').id;
				json['operation_context'] = 'workspace_migration';
			}
			json['operation_type'] = 'export_set';
		}

		return json;
	}
}
