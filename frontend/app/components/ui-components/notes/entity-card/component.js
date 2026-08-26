import Component from '@glimmer/component';
import TimeUtil from 'freshservice/utils/time-util';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class UiComponentsCommonModuleConversationCardComponent extends Component {
	@service moment;
	@service intl;
	@service dateTimeFormats;
	@service currentUser;

	isPrivateNote = this.model.private;
	
	get emailIdsText() {
		return this.model?.notifyEmails?.map(email => email.value).join?.(', ');
	}

	get canViewContact() {
		return this.currentUser.hasAbility('view_contacts');
	}

	get model() {
		return this.args?.entity;
	}

	get attachmentsCount() {
		return this.model.attachments?.length + this.model.cloudAttachments?.length + this.model.cloudFiles?.length;
	}

	get convTimeInfoText() {
		let createDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(this.args?.entity?.createdAt, this.moment, this.dateTimeFormats);
		let relativeDateText = TimeUtil.getRelativeDateFromNow(this.args?.entity?.createdAt, this.moment);
		let text = this.intl.t(`fs.common.modules.notes.timestamp`, {
			relativeDate: relativeDateText,
			absoluteDate: createDateText

		});

		return text;
	}

	get convEmailInfoText() {
		return this.intl.t(`fs.common.modules.notes.notified_to`, {
			emailIdsText: this.emailIdsText
		});
	}

	@action
	deleteAttachment(type, targetFile) {
		this.args.deleteAttachment(this.args.entity.id, type, targetFile)
	}
}
