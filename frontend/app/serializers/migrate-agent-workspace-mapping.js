import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class MigrateAgentWorkspaceMapping extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	attrs = {
		sourceWorkspace: {
			embedded: 'always',
		},
		targetWorkspace: {
			embedded: 'always',
		},
		groupMappings: {
			embedded: 'always',
		}
	}

	serialize() {
		let json = super.serialize(...arguments);
		json.source_workspace_id = +json.source_workspace.workspace.id;
		json.target_workspace_id = +json.target_workspace.workspace.id;
		delete json.source_workspace;
		delete json.target_workspace;

		json.group_mappings = json.group_mappings.map((mapping) => ({
			source_group_id: +mapping.source_group.id,
			target_group_id: +mapping.target_group.id,
		}));
		return json;
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if(requestName === 'findAll') {
			payload["migrate-agent-workspace-mappings"] = [];
			if (payload.data_migration_mappings) {
				payload.data_migration_mappings.forEach((item) => {
					item.sourceWorkspace = {
						id: item.source_workspace_id
					};
					item.targetWorkspace = {
						id: item.target_workspace_id
					}
					item.group_mappings.forEach((mapping, index) => {
						mapping.id = `${item.id}${index}`;
						mapping.sourceGroup = {
							id: mapping.source_group_id
						};
						mapping.targetGroup = {
							id: mapping.target_group_id
						}
					});
				});
			}
			payload["migrate-agent-workspace-mappings"] = payload.data_migration_mappings;
			delete payload.data_migration_mappings;
		}

		if(requestName === 'createRecord') {
			payload.data_migration_mapping.group_mappings.forEach((mapping, index) => {
				mapping.id = `${payload.data_migration_mapping.id}${index}`;
				mapping.sourceGroup = {
					id: mapping.source_group_id
				};
				delete mapping.source_group_id;
				mapping.targetGroup = {
					id: mapping.target_group_id
				}
				delete mapping.target_group_id
			});
			payload.data_migration_mapping.sourceWorkspace = {
				id: payload.data_migration_mapping.source_workspace_id
			}
			delete payload.data_migration_mapping.source_workspace_id;
			payload.data_migration_mapping.targetWorkspace = {
				id: payload.data_migration_mapping.target_workspace_id
			}
			delete payload.data_migration_mapping.target_workspace_id;
			payload['migrate-agent-workspace-mapping'] = payload.data_migration_mapping;
			delete payload.data_migration_mapping;
		}

		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}
}
