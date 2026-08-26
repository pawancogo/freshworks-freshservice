import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class Article extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		},
		cloudFiles: {
			deserialize: 'records'
		},
		cloudAttachments: {
			serialize: 'records'
		},
		approvals: {
			deserialize: 'records'
		}
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload) {
		// normalize tags back to key value pairs
		if ('tags' in payload.article) {
			payload.article.tags = payload.article.tags.map(tag => {
				return {
					value: tag
				}
			});
		}

		if ('keywords' in payload.article) {
			payload.article.keywords = payload.article.keywords.map(keyword => {
				return {
					value: keyword
				}
			});
		}

		if ('author' in payload.article) {
			payload.article.author = {
				...payload.article.author,
				user_id: payload.article.author.id,
				value: payload.article.author.name
			};
		}

		return super.normalizeFindRecordResponse(...arguments);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		if ('tags' in json) {
			json.tags = json.tags.map(tag => tag.value);
		}

		if ('keywords' in json) {
			json.keywords = json.keywords && json.keywords.map(keyword => keyword.value);
		}

		// this._super(snapshot, options) changing '' => null, so setting it back here
		if ('review_date' in json && json.review_date === null) {
			json.review_date = '';
		}

		if ("translated_category_name" in json && json.translated_category_name.length === 0) {
			delete json.translated_category_name;
		}

		if ("translated_folder_name" in json && json.translated_folder_name.length === 0) {
			delete json.translated_folder_name;
		}

		if ('author' in json) {
			// for edit and new case
			json.user_id = json.author.user_id;
			delete json.author;
		}

		if ('attachment_ids' in json && (typeof json['attachment_ids'] !== 'undefined')) {
			json.attachments = json.attachment_ids.map(id => parseInt(id));
			//Handling below special case for article from external url creation
			if (snapshot.attributes()?.url) {
				delete json.attachments;
			}
		}

		if ("cloud_attachments" in json && json.cloud_attachments.length !== 0) {
			json.cloud_attachments = json.cloud_attachments.map(cloudAttachment => ({
				id: parseInt(cloudAttachment.id),
				name: cloudAttachment.name,
				attachment_url: cloudAttachment.attachmentUrl,
				provider: cloudAttachment.provider
			}));
		}

		if (snapshot.adapterOptions?.isOverrideCall) {
			json.title = snapshot.attributes().title;
			const SafeDescription = snapshot.attributes().description?.string;
			json.description = SafeDescription || snapshot.attributes().description;
		}

		delete json.attachment_ids;
		delete json.category_id;
		return json;
	}
}
