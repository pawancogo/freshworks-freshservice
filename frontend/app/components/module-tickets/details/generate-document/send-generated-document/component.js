import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { reads } from 'macro-decorators';
import { SR_REQUESTED_ITEM_STAGE_UPDATE_URL } from 'freshservice/constants/service-requests/common';
import { isEmpty } from '@ember/utils';
import { OBJECT_UTILS } from 'freshservice/utils/common';
import { camelize } from '@ember/string';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { handleException } from 'freshservice/utils/roles-utils';

const FULFILLED_STAGE_ID = 4;

export default class GenerateDocumentComponent extends Component {
	@service intl;
	@service flashMessages;
	@service fetch;
	@service store;
	@service currentUser;
	@service currentAccount;
	@service conversation;
	@service pubsub;
	@service marketplaceAdapter;

	@reads('args.configs') configs;

	tooltipDelay = 100;
	replyEditorElementId = '#document-reply-editor';

	@tracked replyModel;
	@tracked emailReplyModel;
	@tracked showCc = false;
	@tracked showBcc = false;
	@tracked fromOptions = [];
	@tracked selectedFromOption = null;

	constructor() {
		super(...arguments);
		this.replyModel = this.store.createRecord('conversation', {});
		this.emailReplyModel = this.intl.t(
			'fs.module_admin.document_templates.signing_mail_content',
			{ name: this.configs.ticketModel?.requester?.name }
		);
		this.initData();
	}

	get requesterNoteMeta() {
		const additionalEmailHash = this.getAdditionalEmailHash();
		const body = this.replyModel.body?.string || this.replyModel.body;
		return {
			body: body,
			from_email: this.replyModel.fromEmail,
			...additionalEmailHash,
		}
	}

	get emailMeta() {
		return {
			title: this.intl.t('fs.module_admin.document_templates.signing_email_title_subject'),
			subject: this.intl.t('fs.module_admin.document_templates.signing_email_title_subject'),
			message: this.emailReplyModel,
		}
	}

	getValidEmails(emailList) {
		if (emailList) {
			let validEmailList = emailList
				.filter((email) => {
					return email.isValid;
				})
				.map((item) => item.details);
			return validEmailList;
		}
	}

	getAdditionalEmailHash() {
		let filteredCcEmails = this.getValidEmails(this.replyModel.ccEmails);
		let filteredBccEmails = this.getValidEmails(this.replyModel.bccEmails);

		return {
			cc_emails: !isEmpty(filteredCcEmails) ? filteredCcEmails : [],
			bcc_emails: !isEmpty(filteredBccEmails) ? filteredBccEmails : [],
		};
	}

	/**
	 * This initializes the froala editor which holds the content
	 * for the mail in which the ticket will be tagged along is sent once the document is generated
	 */
	initReplyEditor(templateInfo, signatureInfo) {
		this.showCc = templateInfo.cc_emails?.length > 0;
		this.showBcc = templateInfo.bcc_emails?.length > 0;

		this.replyModel.ccEmails = this.conversation.buildSavedEmailObject(
			templateInfo.cc_emails
		);
		this.replyModel.bccEmails = this.conversation.buildSavedEmailObject(
			templateInfo.bcc_emails
		);

		let url;
		let urlSuffix = `/a/tickets/${this.configs.ticketModel.id}`;
		if (this.currentAccount.hasFeature('multiple_portals_itsm') &&
			this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') &&
			!this.currentAccount.hasFeature('msp_plugin')
		) {
			url = templateInfo.resolved_portal_url + urlSuffix;
		} else {
			url = window.location.origin + urlSuffix;
		}
		let signature = `${
			signatureInfo.signature
				? signatureInfo.signature
				: this.currentUser.userName
		}`;

		let template = this.intl.t(
			'fs.module_admin.document_templates.reply_template',
			{
				requesterName: this.configs.ticketModel.requester.name,
				ticketLink: url,
				signature: signature,
			}
		);

		this.replyModel.body = template;
	}

	// will be called when send document api is triggered and completed
	automateSendDocumentCallback(loading) {
		// This callback is used to disable the 'generate and send' in the parent component
		if (this.args.automateSendDocument?.callback) {
			this.args.automateSendDocument.callback(loading);
		}
	}

	@action
	initData() {
		this.getReplyTemplate.perform();
		this.getReplyConfigs();
	}

	@action
	generateFromOptions() {
		let workspaceID = this.currentAccount.isMultiWorkspaceMode
			? this.configs.ticketModel.workspaceId
			: null;
		this.fromOptions = this.conversation.generateFromOptions(
			this.emailConfigs,
			workspaceID
		);
		let selectedFromEmail = this.conversation.getSlectedFromEmail(
			this.fromOptions,
			this.configs.ticketModel.emailConfigId
		);

		if (selectedFromEmail) {
			this.replyModel.fromEmail = selectedFromEmail.value;
			this.selectedFromOption = selectedFromEmail;
		}
	}

	/**
	 * This task is used to fetch the email configs for special work space id associated with the ticket incase of multi workspace
	 */
	@(task(function* () {
		if (this.currentAccount.isMultiWorkspaceMode) {
			yield this.store
				.query('emailConfig', {
					workspace_id: this.configs.ticketModel.workspaceId,
				})
				.then((resp) => {
					this.emailConfigs = resp;
					this.generateFromOptions();
				});
		} else {
			yield this.store
				.findAll('emailConfig')
				.then((response) => {
					this.emailConfigs = response;
					this.generateFromOptions();
				})
				.catch(() => {
					this.flashMessages.danger(
						this.intl.t('fs.errors.something_went_wrong')
					);
				});
		}
	}).drop())
	getEmailConfigs;

	/**
	 * This action is used to fetch the 'from address'(sender of the email)
	 */
	@action
	getReplyConfigs() {
		this.emailConfigs = this.store.peekAll('emailConfig');
		// Incase of multi work space we load all email configs at once, whereas for esm we only load specific ws's email config
		if (this.currentAccount.isMultiWorkspaceMode) {
			this.getEmailConfigs.perform();
		} else {
			if (this.emailConfigs.length) {
				this.generateFromOptions();
			} else {
				this.getEmailConfigs.perform();
			}
		}
	}

	/**
	 * This task fetches all the basic informations for constructing the mail to be sent once doc is sent.
	 */
	@(task(function* () {
		yield this.configs.ticketModel
			.replyTemplate()
			.then((data) => {
				this.initReplyEditor(data.reply_template, data.meta);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}).drop())
	getReplyTemplate;

	@(task(function* () {
		const ticketModel        = this.args.configs.ticketModel;
		const reqItem               = this.args.configs.reqItem;
		const esignProvider         = this.args.configs.esignProvider;
		const activeDocumentId      = this.args.configs.newActiveDocumentId;
		const url = `requested_documents/${activeDocumentId}`;

		yield this.fetch.request(url).then(async (res) => {
			let signers = [];
			if (this.currentAccount.hasTempFeature('esm_esign_clone_fix')) {
				signers = res.resolved_properties.signatures;
			} else {
				// Filter out duplicate signers based on order
				signers = res.resolved_properties.signatures
					.filter((signature, index, self) => self.findIndex(s => s.order === signature.order) === index);
			}
			const template = this.args.configs.template;
			const payload = {
				requested_item_id: reqItem.id,
				document_id: res.id,
				esign_provider: esignProvider.esignProviderName,
				ticket_id: ticketModel.id,
				document_s3_url: res.presigned_url,
				document_meta: {
					coordinate_system: template?.coordinate_system || {},
					page_layout: template?.page_layout || {}
				},
				document_signers: signers
					.map(signature => ({
						email: signature.signer?.email,
						name: signature.signer?.name,
						id: signature.id,
						order: signature.order,
						x: signature.x,
						y: signature.y,
						page: signature.page,
						width: signature.width,
						height: signature.height
					})),
				is_regenerated: res.version_id > 1,
				email_meta: this.emailMeta,
			};
			this.marketplaceAdapter.publishEvent({ type: MarketplaceConstants.eventMap['ticket']['sendForESign'], data: { payload } });
			/** Set the esign provider for the requested document. This esign provider will be used for the further flow */
			await this.fetch.request(url, { method: 'PATCH', body: {
				esign_app_id: esignProvider.id,
				reply_note: this.requesterNoteMeta
			} });
		});
	}).drop()) sendDocumentForEsignMkp;

	/**
	 * This task is triggered when an esign document is sent and refreshes the signature status of how many signatures
	 * completed
	 */
	@(task(function* () {
		let url = `catalog/requested_items/${this.configs.reqItem.id}/signature-requests`;
		let signatureReqObj = this.configs.signatureProperties.map((prop) => {
			let signatureLabel = camelize(prop.label);
			return {
				name: this.configs.newSignatureModel[`${signatureLabel}SigneeName`],
				email_address:
					this.configs.newSignatureModel[`${signatureLabel}SigneeEmail`],
				order: prop.order,
				label: prop.label,
			};
		});

		let configs = this.configs;

		const apiToCall = this.args.isNonNativeEsignProvider ? () => this.sendDocumentForEsignMkp.perform() : () => this.fetch
			.request(url, {
				method: 'POST',
				body: {
					template_id: configs.template?.id,
					attachment_id: configs.attachment?.id,
					email_meta: this.emailMeta,
					reqItemId: this.configs.reqItem.id,
					signature_meta: signatureReqObj,
					requester_note_meta: this.requesterNoteMeta,
				},
			});

		yield apiToCall()
			.then(() => {
				this.flashMessages.success(
					this.intl.t(
						'fs.module_admin.document_templates.document_generated_and_sent_esign'
					)
				);
				this.args.closeModal(true);
			})
			.catch((error) => {
				handleException({
					errors: error?.errors || [],
					fallbackLocaleKey: 'fs.errors.something_went_wrong',
					flashMessages: this.flashMessages,
					intl: this.intl
				});
			}).finally(() => {
				this.automateSendDocumentCallback(false);
			});
	}).drop())
	sendDocumentForEsign;

	/**
	 * This task is collective task to send the conversation reply and update the SR item stage
	 */
	@(task(function* () {
		let additionalEmailHash = this.getAdditionalEmailHash();
		let body = this.replyModel.body?.string || this.replyModel.body;
		let options = {
			method: 'POST',
			body: {
				body: body,
				from_email: this.replyModel.fromEmail,
				attachments: [this.configs.generatedPdfDocument?.id],
				requested_document_attributes: {
					template_id: this.configs.template?.id,
					requested_item_id: this.configs.reqItem.id,
					active: 1,
				},
				...additionalEmailHash,
			},
		};
		yield this.fetch
			.request(
				`tickets/${this.configs.ticketModel?.id}/reply-document`,
				options
			)
			.then(async () => {
				this.flashMessages.success(
					this.intl.t(
						'fs.module_admin.document_templates.document_generated_and_sent'
					)
				);
				this.updateReqStage.perform({ stage: FULFILLED_STAGE_ID });
				this.pubsub.trigger('ticketDetails-refreshConversations--pubsubEvent');
				this.args.closeModal(true);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			}).finally(() => {
				this.automateSendDocumentCallback(false);
			});
	}).drop())
	sendReplyWithDocument;

	/**
	 * This task is used to updated the SR item status/stage
	 */
	@(task(function* (reqParams) {
		let srId = this.configs.reqItem.ticket.id;
		let reqItemUpdateStageUrl = this.intl.formatMessage(
			SR_REQUESTED_ITEM_STAGE_UPDATE_URL,
			{ srId, reqItemId: this.configs.reqItem.id }
		);
		let options = {
			method: 'PATCH',
			body: reqParams,
		};
		yield this.fetch
			.request(reqItemUpdateStageUrl, options)
			.then((reqItem) => {
				this.store.pushPayload(reqItem);
			})
			.catch(() => {
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			}).finally(() => {
				this.configs.reqItem.reload();
			});
	}).drop())
	updateReqStage;

	@action
	sendDocument() {
		if (
			!this.replyModel.body ||
			(OBJECT_UTILS.isObject(this.replyModel.body) &&
				!this.replyModel.body.string)
		) {
			this.flashMessages.danger(
				this.intl.t('fs.module_admin.document_templates.reply_mandatory')
			);
		} else {
			if (this.args.sendForEsign) {
				this.sendDocumentForEsign.perform();
			} else {
				this.sendReplyWithDocument.perform();
			}
		}
	}

	@action
	onTriggerSendDocument() {
		if (this.args.automateSendDocument?.trigger) {
			this.automateSendDocumentCallback(true);
			this.sendDocument();
		}
	}
}
