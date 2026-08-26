import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { inject as service } from '@ember/service';
import { serializeCustomFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';
import { isObjectEmpty } from 'freshservice/utils/common';

export default class ServiceSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	@service moment;

	primaryKey = 'display_id';

	attrs = {
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		},
		cloudFiles: {
			serialize: 'records',
			deserialize: 'records'
		}
	};

  normalizeResponse(store, primaryModelClass, payload) {
		const updateRefId = (service) => {
			service.asset_ref_id = service.id;
			delete service.id;
		};
		if (payload.services) {
			payload.services.forEach(updateRefId);
		} else {
			updateRefId(payload.service);
		}
		return super.normalizeResponse(...arguments);
  }

	serialize(snapshot, options) {
		const record = snapshot.record;
		const json = super.serialize(snapshot, options);
		record.assignedOn && (json.assigned_on = record.assignedOn);
		record.endOfLife && (json.end_of_life = this.moment.moment(record.endOfLife).format('YYYY-MM-DD'));
		record.departmentId?.id && (json.department_id = record.departmentId.id);
		record.userId?.id && (json.user_id = record.userId.id);
		if(record.groupId) json.group_id = parseInt(record.groupId);
		if(record.agentId) json.agent_id = parseInt(record.agentId);
		json.attachments = json.attachment_ids?.map((id) => parseInt(id));
		delete json.attachment_ids;
		if(json.cloud_files?.length) {
			json.cloud_attachments = json.cloud_files;
		}
		if (!isObjectEmpty(json.type_fields)) {
			json.type_fields = serializeCustomFields(this.store, json.type_fields, {
				momentService: this.moment,
				module: 'asset',
				removePrefix: true ,
				isEdit: true,
				convertNumberToString: true
			});
		}
		delete json.cloud_files;
		return json;
	}
}
