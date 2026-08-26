import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';

import { TABLE_MODULE_CONFIG } from 'freshservice/constants/tickets/attachments-widget';
import { handleException } from 'freshservice/utils/roles-utils';

export default class ModuleTicketsAttachmentsWidgetListComponent extends Component {

	@service store;
	@service intl;
	@service flashMessages;
	@service attachmentsWidget;

	@reads('args.ticketModel') ticketModel;

	@tracked rows;
	@tracked page;
	@tracked perPage;
	@tracked meta;

	moduleConfig = TABLE_MODULE_CONFIG;

	get attachmentsCount() {
		return this.meta?.count || 0;
	}

	get hasAttachments() {
		return this.attachmentsCount > 0;
	}

	@(task(function*() {
		yield this.attachmentsWidget.getAttachmentsList.perform({
			attachmentsPayload: {
				ticketId : this.ticketModel.id,
				page: this.page,
				per_page: this.perPage,
				attachable_type: this.args.attachableType,
				requested_item_ids: this.args.attachmentSRIds
			}
		})
		.then((attachments) => {
			this.rows = attachments.toArray();
			this.meta = attachments.meta;
		}).catch(e => {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		});
	}).drop()) getAttachmentsList;

	@action
	onPageChange(pageData) {
		this.page = pageData.page;
		this.getAttachmentsList.perform();
	}

	@action
	perPageChange(pageData) {
		this.page = 1; 
		this.perPage = pageData.pageSize;
		this.getAttachmentsList.perform();
	}

	@action setTableData() {
		this.meta = this.args.meta;
		this.rows = this.args.rows;
		this.page = this.args.page;
		this.perPage = this.args.perPage;
	}
}
