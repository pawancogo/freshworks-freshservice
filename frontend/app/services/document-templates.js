import Service, { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { API_URLS } from 'freshservice/constants/admin/document-templates/esign-settings';

import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { workspaceIdFromUrl } from 'freshservice/utils/document-template';
import { 
	EXTRACT_DOCUMENT_PDF_URL, 
	PDF_PREVIEW_PROGRESS_URL, 
	PDF_URL_MAX_RETRIES, 
	PDF_URL_POLLING_INTERVAL 
} from 'freshservice/constants/admin/document-templates/form';

export default class DocumentTemplateService extends Service {
	@service fetch;
	@service intl;
	@service currentAccount;

	moduleKeysConfig = {
    "requester": {
        name: "dynamic_requester", // matches with PLACEHOLDERS_CONFIG key
        label: this.intl.t("fs.common.placeholder.nav_tabs.requester")
    },
	"requested_for": {
		name: "requested_for", // matches with PLACEHOLDERS_CONFIG key
		label: this.intl.t("fs.common.requested_for")
	},
};

	wsUrlPrefix = workspaceUrlPrefix();
	currentWorkspaceId = workspaceIdFromUrl();

	get isDocListViewEnabled() {
		return this.currentAccount.hasTempFeature('esm_doc_list_view');
	}

	@(task(function * () {
		const url =  this.intl.formatMessage(API_URLS.GET_DEFAULT_ESIGN_PROVIDER_URL, { workspaceId: this.currentWorkspaceId });
		return yield this.fetch.request(url, { method: 'GET' });
	})) fetchDefaultEsignProvider;

	@task(function* (attachmentId, templateId) {
		// 1. Start the PDF generation
		const pdfGenerationUrl = `${this.wsUrlPrefix}${EXTRACT_DOCUMENT_PDF_URL}`;
		const body = { attachment_id: attachmentId };
		// During document template create we won't be having templateId
		if(templateId) {
			body.template_id = templateId;
		}
		yield this.fetch.request(pdfGenerationUrl, { method: 'POST', body: body});

		// 2. Poll preview_progress api until status === 'ready'
		let previewProgress;
		const pdfPollingUrl = `${this.wsUrlPrefix}${this.intl.formatMessage(PDF_PREVIEW_PROGRESS_URL, { attachmentId: attachmentId })}`;
		let retryCount = 0;
		const maxRetries = PDF_URL_MAX_RETRIES;

		while (retryCount < maxRetries) {
			yield timeout(PDF_URL_POLLING_INTERVAL);
			retryCount++;

			previewProgress = yield this.fetch.request(pdfPollingUrl);

			if (previewProgress.status === 'ready') {
				// 3. PDF generation complete
				return previewProgress.pdf_attachment;
			} else if(previewProgress.status === 'failed') {
				if (previewProgress.error_code === 'invalid_file') {
					const error = new Error('Invalid file uploaded');
					error.code = 'invalid_file';
					throw error;
				} else {
					throw new Error('PDF generation failed');
				}
			}
		}

		// Timed out
		const error = new Error('PDF generation timed out');
		throw error;
	}).drop()
	getPdfAttachment;

	@(task(function* (ticketId) {
		return yield this.fetch.request(`tickets/${ticketId}/document_fulfillment_settings`).then((res) => {
			return res.service_items.reduce((acc, item) => {
				return {
					...acc,
					[item.id]: item.document_fulfillment_settings
				};
			}, {});
		});
	}).drop()) getFulFillmentSettings;

	getAllPlaceholdersMap(placeholderConfig, placeholdersMap = {}) {
		placeholderConfig.forEach((placeholder) => {
			if (placeholder.type === 'group') { // group of placeholders
				this.getAllPlaceholdersMap(placeholder.placeholders, placeholdersMap);
			} else {
				placeholdersMap[placeholder.value] = placeholder;
				if (placeholder.placeholders) { // nested placeholders
					this.getAllPlaceholdersMap(placeholder.placeholders, placeholdersMap);
				}
			}
		});
		return placeholdersMap;
	}

	@task(function* () {
		const response = yield this.fetch.request(`${this.wsUrlPrefix}admin/document_templates/storage-app-placeholder`);
		const placeholdersConfig = {};
		const allPlaceholdersMap = {};
		response.forEach(({ name: moduleKey, type, placeholders }) => {
			if (type !== 'module' || !this.moduleKeysConfig[moduleKey]) return;

			Object.assign(allPlaceholdersMap, this.getAllPlaceholdersMap(placeholders));

            const moduleConfig = this.moduleKeysConfig[moduleKey];

            placeholdersConfig[moduleConfig.name] = () => ({
                name: moduleConfig.name,
                label: moduleConfig.label,
                placeholders
            });
        });
		return { placeholdersConfig, allPlaceholdersMap };
	}).drop() getPlaceholders;
}
