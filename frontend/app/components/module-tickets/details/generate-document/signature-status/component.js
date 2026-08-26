import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { htmlSafe } from '@ember/template';
import { A } from '@ember/array';
import { action } from '@ember/object';
import TimeUtil from 'freshservice/utils/time-util';
import { handleException } from 'freshservice/utils/roles-utils';
import {
	SIGNED,
	AWAITING,
	DECLINED,
	SIGNATURE_CANCELLED,
	SIGNATURE_EXPIRED,
	getTableConfig
} from 'freshservice/constants/admin/document-templates/generate-document';
import { REQUESTED_ITEM_STAGE_KEY_BY_VALUE } from 'freshservice/constants/service-requests/common';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';

export default class SignatureStatusComponent extends Component {

	@service intl;
	@service fetch;
	@service flashMessages;
	@service dateTimeFormats;
	@service moment;
	@service currentAccount;
	@service marketplaceAdapter;
	@service store;

	@reads('args.reqItem') reqItem;
	@reads('args.activeDocument') activeDocument;

	@tracked createdDate = '';
	@tracked signeeList = [];
	@tracked showSignStatusModal = false;
	@tracked signStatusModalTriggerId;

	columns = getTableConfig(this.intl);

	get isSignatureExpired() {
		return this.activeDocument.status === SIGNATURE_EXPIRED;
	}

	get isSignatureCancelled() {
		return this.activeDocument.status === SIGNATURE_CANCELLED;
	}

	get signatureMeta() {
		const total = this.signeeList.length;
		if (!total) return {};

		const counts = {};

		for (const { state } of this.signeeList) {
			counts[state] = (counts[state] || 0) + 1;
		}

		const pendingCount = counts[AWAITING] || 0;
		const signedCount = counts[SIGNED] || 0;
		const signatureDeclined = counts[DECLINED] || 0;
		const signatureExpired = this.isSignatureExpired;
		const signatureCancelled = this.isSignatureCancelled;

		return {
			pendingCount,
			signedCount,
			signatureExpired,
			signatureCancelled,
			signatureDeclined
		};
	}

	/*
	 * This flags handles the showing and hiding of the cancel Signature button
	 */
	get showCancelSignatures() {
		if (!Object.keys(this.signatureMeta).length) return false;
		const { signedCount, signatureDeclined, signatureCancelled, signatureExpired } = this.signatureMeta;
		const isAllSigned = this.signeeList.length === signedCount;

		return !(isAllSigned || signatureDeclined || signatureCancelled || signatureExpired);
	}

	get esignProvider() {
		const esignAppId = this.activeDocument?.esign_app_id;
		return esignAppId ? this.store.peekRecord('esign-app', esignAppId) : null;
	}

	get isNonNativeEsignProvider() {
		return !!this.esignProvider && this.esignProvider?.id > 0;
	}

	get isEsignProviderDisabled() {
		return this.isNonNativeEsignProvider && this.esignProvider?.isDisabled;
	}

	initSignatureList() {
		this.signeeList = A(this.signeeList).sortBy('meta_info.order');
		this.signeeList.forEach((signee, index) => {
			// Prevent sending reminder if the previous signee has not signed or declined
			if (index > 0) {
				let previousSigneeSigned = this.signeeList[index-1].state === SIGNED;
				let previousSigneeDeclined = this.signeeList[index-1].state === DECLINED;
				signee.disable_reminder = previousSigneeDeclined || !previousSigneeSigned;
			}
			// Hide the reminder button if the signature is expired, cancelled, or already signed/declined
			signee.hide_reminder = this.isSignatureExpired || this.isSignatureCancelled || [SIGNED, DECLINED].includes(signee.state);
		});
	}

	@action
	showSignStatus(e) {
		this.getSignaturesStatus.perform();
		this.showSignStatusModal = true;
		this.signStatusModalTriggerId = '#'+e.target.id;
	}

	@action
	onClickViewStatus(e) {
		if (this.isNonNativeEsignProvider) {
			const payload = {
				requested_item_id: this.reqItem.id,
				document_id: this.activeDocument.id,
				esign_provider: this.esignProvider.esignProviderName,
				ticket_id: this.args.serviceRequest.id,
				document_data: {
					...this.activeDocument,
					esign_provider: this.esignProvider.esignProviderName,
					requested_item: {
						id: this.reqItem.id,
						item: {
							id: this.reqItem.item.id,
							name: this.reqItem.item.name
						}
					}
				}
			}
			this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['viewDocumentStatus'], data: payload });
		} else {
			this.showSignStatus(e);
		}
	}

	// Refresh signatures status and document status
	@action
	refreshSignaturesStatus() {
		this.getSignaturesStatus.perform();
		this.args.refreshDocumentStatus();
	}

	/**
	 * This action cancels all the signature signing requests
	 */
	@(task(function*() {
		let url = `requested_documents/${this.activeDocument.id}/cancel`;

		yield this.fetch.request(url, {
			method: 'PUT'
		}).then(() => {
			this.args.refreshDocumentStatus(REQUESTED_ITEM_STAGE_KEY_BY_VALUE.CANCELLED);
			this.flashMessages.success(htmlSafe(this.intl.t('fs.module_admin.document_templates.cancel_signatures_success', {req_item_name: this.reqItem.item.name})));
			this.showSignStatusModal = false;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()) cancelSignatures;

	@(task(function*() {
		let url = `requested_documents/${this.activeDocument.id}/signature_requests`;

		yield this.fetch.request(url)
			.then((response = {}) => {
				if (response.signature_requests?.length) {
					this.signeeList = response.signature_requests;
					this.createdDate = TimeUtil.formatDate(this.signeeList[0]?.created_at, this.dateTimeFormats.getFormat['fullDateTimeAt'], this.moment);
					this.initSignatureList();
				}
			}).catch((error) => {
				handleException({
					errors: error.errors || [],
					fallbackLocaleKey: 'fs.errors.something_went_wrong',
					flashMessages: this.flashMessages,
					intl: this.intl
				});
			});
	}).keepLatest()) getSignaturesStatus;
}
