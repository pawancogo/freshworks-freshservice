import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action, computed } from '@ember/object';

import { SR_TYPES } from 'freshservice/constants/ticket';
import { openLinksInNewTab, removeInlineStyle } from 'freshservice/utils/common';
import { CONV_CONTAINER_CLASS } from 'freshservice/constants/tickets/conversation';
import TimeUtil from 'freshservice/utils/time-util';

export default class ModuleTicketsDetailsDescriptionComponent extends Component {
	@service intl;
	@service currentAccount;
	@service currentUser;
	@service moment;
	@service dateTimeFormats;
	@service moduleFields;
	@service conversation;

	canDeleteAttachment = !this.args.ticketModel.archived && this.currentUser.hasScopedAbilities(["edit_ticket_properties"], this.args.ticketModel);
	descContainerClass = CONV_CONTAINER_CLASS;

	@tracked ticketData = this.args.ticketModel;
	@tracked attachments = this.args.ticketModel.attachments.toArray();
	@tracked cloudFiles = this.args.ticketModel.cloudFiles.toArray();
	@tracked ccEmailIds = this.args.ticketModel.ticketCcEmails?.join(', ');

	get isSR() {
		return SR_TYPES.includes(this.args.ticketModel.type);
	}

	@computed('moduleFields.moduleFieldsUpdated')
	get ticketSources() {
		return this.moduleFields.ticketSourceFieldValuesMap;
	}

	get requestedFor(){
		if(this.currentUser.userId == this.ticketData.requestedFor?.id){
			return this.intl.t('fs.common.self');
		}else {
			return this.ticketData.requestedFor?.name;
		}
	}

	get ticketReportedTimeMessage() {
		let absoluteDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(this.ticketData.createdAt, this.moment, this.dateTimeFormats);
		let relativeDateText = TimeUtil.getRelativeDateFromNow(this.ticketData.createdAt, this.moment);

		let msg = this.intl.t(`fs.tickets.reported_on`, {
			relativeDate: relativeDateText,
			absoluteDate: absoluteDateText
		});

		return msg;
	}

	get sourceName() {
		return this.ticketSources.get(this.ticketData.source);
	}

	get attachmentsCount() {
		return this.attachments.length + this.cloudFiles.length;
	}
	
	@action
	deleteAttachment(targetFile) {
		this.attachments.removeObject(targetFile);
	}

	@action
	deleteCloudFile(targetFile){
		this.cloudFiles.removeObject(targetFile);
		this.ticketData.cloudFiles.removeObject(targetFile);
		targetFile.deleteRecord();
	}

	@action
	modifyStyles() {
		openLinksInNewTab(this.descContainerClass);
		removeInlineStyle(this.descContainerClass);
	}
}
