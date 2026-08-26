import Component from '@glimmer/component';
import EmberObject from '@ember/object';

import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { validator, buildValidations } from 'ember-cp-validations';
import { getOwner } from '@ember/application';

import {
	REQUESTED_ITEM_STAGE_OPTIONS,
	REQUESTED_ITEM_STAGE_KEY_BY_VALUE,
	SR_REQUESTED_ITEM_STAGE_UPDATE_URL,
	LOANER_REQUESTED_ITEM_STAGE_OPTIONS,
	LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE,
	DOCUMENT_REQUESTED_ITEM_STAGE_OPTIONS
} from 'freshservice/constants/service-requests/common';

export default class ModuleTicketsDetailsRequestedItemsStageDropdownComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service store;

	@tracked showReqStageCancelModal = false;

	requestedItemStages = this.args.isLoaner ? LOANER_REQUESTED_ITEM_STAGE_OPTIONS
		: (this.args.isDocument ? DOCUMENT_REQUESTED_ITEM_STAGE_OPTIONS : REQUESTED_ITEM_STAGE_OPTIONS);

	cancelStageId = this.args.isLoaner ? LOANER_REQUESTED_ITEM_STAGE_KEY_BY_VALUE['CANCELLED']
		: REQUESTED_ITEM_STAGE_KEY_BY_VALUE['CANCELLED'];

	// eslint-disable-next-line ember/no-classic-classes
	formObj = EmberObject.extend({ remarks: null })
		.reopen(buildValidations({ remarks: validator('presence', true) }))
		.create(getOwner(this).ownerInjection());

	get currentStage() {
		let currStage = this.requestedItemStages.find(stage => stage.id === this.args.reqItem.stage.id);
		return this.intl.t(currStage.name);
	}

	@action
	changeReqItemStage(stageId, dropdown) {
		dropdown.actions.close();
		if (this.args.onBeforeStageChange?.(stageId, this.args.stageUpdateFromEditForm)) return;
		if (stageId === this.cancelStageId) {
			this.showReqStageCancelModal = true;
		} else {
			this.updateReqStage.perform({
				stage: stageId
			});
		}
	}

	@action
	async submitRemark(remarkObj) {
		let { validations } = await remarkObj.validate();

		if (validations.isValid) {
			this.updateReqStage.perform({
				stage: this.cancelStageId,
				remarks: remarkObj.remarks
			});
			this.closeReqStageModal();
		}
	}

	@action
	closeReqStageModal() {
		this.showReqStageCancelModal = false;
		set(this.formObj, 'remarks', null);
	}

	@(task(function* (reqParams) {
		let srId = this.args.reqItem.ticket.id;
		let reqItemUpdateStageUrl = this.intl.formatMessage(SR_REQUESTED_ITEM_STAGE_UPDATE_URL, {srId, reqItemId: this.args.reqItem.id});
		let options = {
			method: "PATCH",
			body: reqParams
		}
		yield this.fetch.request(reqItemUpdateStageUrl, options)
			.then((reqItem) => {
				this.store.pushPayload(reqItem);
				this.flashMessages.success(this.intl.t('fs.service_request.requested_item_stage_updated'));
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
			});

	}).drop()) updateReqStage;

}
