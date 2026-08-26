import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import snakecaseCamelcase from 'freshservice/utils/snakecase-camelcase';

export default class Documents extends Component {
	@service store;

	@reads('args.documents') documents;
	@reads('args.documentsTotalCount') documentsTotalCount;

	@tracked selectedDocument;
	@tracked selectedServiceRequest;
	@tracked modalTriggerId;
	@tracked showDocumentPreview = false;

	@action
	onClickDocument(requestedDocument, e) {
		if (requestedDocument.attachment) {
			this.modalTriggerId = e.target.id;
			this.store.pushPayload({ attachment: [requestedDocument.attachment] })
			this.selectedDocument = this.store.peekRecord('attachment', requestedDocument.attachment.id);
			this.selectedServiceRequest = snakecaseCamelcase(requestedDocument.service_request);
			this.showDocumentPreview = true;
		}
	}

	@action
	onClosePreview() {
		this.modalTriggerId = null;
		this.selectedDocument = null;
		this.selectedServiceRequest = null;
		this.showDocumentPreview = false;
	}
}
