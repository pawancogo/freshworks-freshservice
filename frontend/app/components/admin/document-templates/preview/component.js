import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { handleException } from 'freshservice/utils/roles-utils';

export default class AdminDocumentTemplatesPreviewComponent extends Component {

	@service documentTemplates;
	@service flashMessages;
	@service intl;

	@reads('args.model') model;

	@tracked pdfAttachmentUrl;

	get signatureList() {
		return this.model.signatureInfo || [];
	}

	constructor() {
		super(...arguments);
		if (this.model.pdfAttachment?.attachment_url) {
			this.pdfAttachmentUrl = this.model.pdfAttachment.attachment_url;
		} else {
			this.getPdfAttachmentData.perform();
		}
	}

	@task(function* () {
		const attachments = this.model.attachments?.toArray();
		const attachmentId = attachments[0]?.id;
		yield this.documentTemplates.getPdfAttachment.perform(attachmentId, this.model.id)
			.then((pdfAttachment) => {
				this.pdfAttachmentUrl = pdfAttachment.attachment_url;
			}).catch((e) => {
				console.error(e);
				handleException({
					errors: e.errors || [],
					fallbackLocaleKey: 'fs.errors.something_went_wrong',
					flashMessages: this.flashMessages,
					intl: this.intl
				});
			});
	}).drop()
	getPdfAttachmentData;
}
