import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import v4 from 'uuid/v4';
import { isEmpty } from '@ember/utils';
import { isFroalaHtmlVisuallyEmpty } from 'freshservice/utils/common';

export default class TicketTemplateSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		templateData: {
			serialize: 'records',
			deserialize: 'records',
			embedded: 'always'
		}
	};

	normalizeFindRecordResponse(store, modelClass, payload, id, requestType) {
		let template = payload.ticket_template;
		if (template?.template_data) {
			let templateData = template.template_data
			templateData.id = v4();
			templateData.tags = templateData.tags?.map(tag => ({ name: tag }));

			Object.keys(templateData).forEach((key) => {
				// Description can be non-empty HTML (e.g. <p><br></p> or nested empty divs) while visually blank — same as CP validation (getFroalaEditorContent).
				if (key === 'description' && isFroalaHtmlVisuallyEmpty(templateData[key])) {
					delete templateData[key];
				} else if (isEmpty(templateData[key])) {
					if (key === 'type') {
						templateData[key] = 'Incident';
					} else {
						delete templateData[key];
					}
				}
			});
		}

		return super.normalizeFindRecordResponse(store, modelClass, payload, id, requestType);
	}
}
