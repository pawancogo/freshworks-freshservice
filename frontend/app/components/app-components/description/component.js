import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { getOwner } from '@ember/application';

import { openLinksInNewTab, removeInlineStyle } from 'freshservice/utils/common';

import { LIFECYCLE_SUPPORTED_MODULES, LC_ATTACHMENT_STATE } from 'freshservice/constants/lifecycle-handler';

// TO DO: Remove ticket moudle name usages as this is generic component
export default class AppComponentsDescriptionComponent extends Component {

	@service intl;
	@service currentAccount;
	@service moment;
	@service dateTimeFormats;
	@service marketplaceAdapter;

	@tracked brAttachmentState = this.model.brFieldStates?.attachment_ids || {};

	descContainerClass = `${this.args.moduleName}-details-description-container`;

	hasLifeCycleSupport = LIFECYCLE_SUPPORTED_MODULES.includes(this.args.moduleName);

	constructor() {
		super(...arguments);

		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.args.moduleName)}`);
	}
	
	get model() {
		return this.args.model;
	}

	get attachmentList() {
		return this.model.attachments?.toArray() || [];
	}

	get cloudFilesList() {
		return this.model.cloudFiles?.toArray() || [];
	}

	get descriptionCustomClass() {
		let customClass;
		if (this.model.employeeOnboardingData) {
			customClass = "ticket-eod";
		} else if (this.model.phoneCallData) {
			customClass = "ticket-freshcaller";
		}
		return customClass;
	}

	get descBRClass() {
		return this.args.toggleDescForBR ? 'hide' : '';
	}

	get hideAttachments() {
		return ! this.marketplaceAdapter.interfaceFormProperties.ticket["attachments-hidden"] || this.args.moduleName === 'requested-item';
	}

	get hideBothDescAndAttachment() {
		return this.args.toggleDescForBR && (this.attachmentFieldState?.hidden || !this.hideAttachments || !(this.attachmentList.length || this.cloudFilesList.length));
	}

	get eobFieldRowStyle() {
		const rowNum = Math.round(this.model.employeeOnboardingData.length / 2);
		return `grid-template-rows: repeat(${rowNum}, 0fr);`
	}

	get eofFieldRowStyle() {
		const rowNum = Math.round(this.model.employeeOffboardingData?.field_data.length / 2);
		return `grid-template-rows: repeat(${rowNum}, 0fr);`
	}

	// Disabling description via CLC should remove delete, download options from attachments
	// Replacing BR's editable/required from CLCs condition. Since hiding attachments via CLC is not possible, retaining BR's hidden state
	get attachmentFieldState() {
		if (this.hasLifeCycleSupport && this.moduleService?.isDescLockedByCLC) {
			return { ...LC_ATTACHMENT_STATE, hidden: this.brAttachmentState.hidden }
		}
		return this.brAttachmentState;
	}

	@action
	deleteAttachment(targetFile) {
		this.model.attachments.removeObject(targetFile);
	}

	@action
	deleteCloudFiles(targetFile) {
		this.model.cloudFiles.removeObject(targetFile);
	}

	@action
	applyBRState() {
		this.brAttachmentState = this.model.brFieldStates?.attachment_ids;
	}

	@action
	modifyStyles() {
		if(this.args.openLinksInNewTab) {
			openLinksInNewTab(this.descContainerClass);
		}
		removeInlineStyle(this.descContainerClass);
	}
}
