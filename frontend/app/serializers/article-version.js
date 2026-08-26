import ApplicationSerializer from "./application";
import { EmbeddedRecordsMixin } from "@ember-data/serializer/rest";

export default class ArticleVersionSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	attrs = {
		updatedBy: {
			deserialize: "records"
		},
		createdBy: {
			deserialize: "records"
		},
		childVersions: {
			deserialize: "records"
		},
		parentVersion: {
			deserialize: "records"
		},
		attachments: {
			deserialize: 'records'
		},
		cloudFiles: {
			deserialize: 'records'
		}
	};

	normalizeFindRecordResponse(store, ModelClass, payload, id, requestName) {
		payload?.article_version?.attachments?.forEach(attachment => (attachment.type = 'attachment'));
		payload?.article_version?.cloud_files?.forEach(cloud_file => (cloud_file.type = 'cloudFile'));
		return super.normalizeFindRecordResponse(store, ModelClass, payload, id, requestName);
	}
}
