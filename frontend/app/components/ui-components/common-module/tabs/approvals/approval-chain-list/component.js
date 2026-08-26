import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import {
	APPROVAL_CHAIN_TYPES_ARRAY,
	API_URLS,
} from 'freshservice/constants/common/approvals';
import { buildUrl } from 'freshservice/utils/common';

export default class EntityDetailsApprovalsChainListComponent extends Component {

	@service fetch;
	@service intl;
	@service flashMessages;
	@service('approval') approvalService;

	@tracked showUpdateConfirmation;
	options = APPROVAL_CHAIN_TYPES_ARRAY;
	updateApprovalTypeId;
	updateChainId;

	get confirmationWarningMessage() {
		return this.intl.t(`fs.common.approval.chain_update_warning.message.${this.args.moduleName}`)
	}

	get apiUrls() {
		return {
			...API_URLS,
			...(this.args.apiOverrides?.urls || {}),
		};
	}

	get apiParams() {
		return {
			moduleName: pluralize(this.args.moduleName),
			displayId: this.args.model.displayId,
			id: this.updateChainId,
			...(this.args.apiOverrides?.params || {}),
		};
	}

	@action
	selectOption(approvalTypeId, chain, dropdown) {
		if (approvalTypeId !== chain.approval_type) {
			this.updateApprovalTypeId = approvalTypeId;
			this.updateChainId = chain.id;
			this.showUpdateConfirmation = true;
		}
		dropdown.actions.close();
	}

	@(task(function* () {
		this.showUpdateConfirmation = false;
		let url = buildUrl(this.apiUrls.CHAIN_UPDATE, this.apiParams);
		try {
			let resp = yield this.fetch.request(url, {
				method: 'PUT',
				body: { "type": this.updateApprovalTypeId }
			});
			if (resp) {
				this.flashMessages.success(this.intl.t('fs.common.approval.approval_chain_rule_updated'));
				this.args.updateApprovalGroupList(resp.approval_chain);
			}
		} catch (error) {
			this.approvalService.handleError(error);
		}
	}).drop()) updateApprovalChain;
}