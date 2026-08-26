import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { htmlSafe } from '@ember/template';

import { showErrorMessages } from 'freshservice/utils/modules/status-page/common';
import { DRAFT_EMAIL_STATES } from 'freshservice/constants/admin/status-page/customization/email';

export default class AdminStatusPageCustomizationEmailComponent extends Component {

	@reads('args.model') statusPageModel;
	@reads('args.model.validations.attrs.settings.reply_email.draft_email.isInvalid') isDraftEmailInValid;
	@reads('args.model.settings.reply_email.verified_email') verifiedEmail;
	@reads('args.model.settings.reply_email.draft_email') draftEmail;
	@reads('args.model.settings.reply_email.verified_type') verifiedEmailType;
	@reads('args.fieldOptions.isDefaultEmailAddress') isDefaultEmailAddress;

	@tracked initialDraftEmail;

	@service flashMessages;
	@service intl;

	constructor() {
		super(...arguments);
		this.initialDraftEmail = this.draftEmail;
	}

	/**
	 * @description: Sets the state of the draft email
	 * states: editable, verification_pending, verified
	 */
	get draftEmailState() {
		if(this.initialDraftEmail !== this.draftEmail || this.isDefaultEmailAddress?.(this.draftEmail)) {
			return DRAFT_EMAIL_STATES.EDITABLE;
		}
		if(this.verifiedEmail === this.draftEmail) {
			return this.verifiedEmailType === 'custom' ? DRAFT_EMAIL_STATES.VERIFIED : DRAFT_EMAIL_STATES.EDITABLE;
		}
		return DRAFT_EMAIL_STATES.VERIFICATION_PENDING;
	}

	get isReplyInputDisabled() {
		return this.draftEmailState !== DRAFT_EMAIL_STATES.EDITABLE;
	}

	get isReplyEmailVerificationPending() {
		return this.draftEmailState === DRAFT_EMAIL_STATES.VERIFICATION_PENDING;
	}

	/**
	 * @description: Check if we can show verify email button
	 */
	get canShowVerifyEmailButton() {
		return this.draftEmail
			&& !this.isReplyEmailVerified
			&& this.draftEmailState === DRAFT_EMAIL_STATES.EDITABLE
			&& !this.isDefaultEmailAddress?.(this.draftEmail);
	}

	get isReplyEmailVerified() {
		return this.statusPageModel.get('settings.reply_email.verified_email') === this.statusPageModel.get('settings.reply_email.draft_email');
	}

	/**
	 * @description: Get text and class name of the status of reply email
	 */
	get replyEmailStatusData() {
		return this.isReplyEmailVerified ? {
			text: 'fs.common.verified',
			className: 'ember-badge-success'
		} : {
			text: 'fs.common.verification_pending',
			className: 'ember-badge-warning'
		}
	}

	get isSameAsSendFromEmail() {
		return this.statusPageModel.get('settings.reply_email.draft_email') === this.statusPageModel.get('emailConfig.replyEmail');
	}

	/**
	 *
	 * @param {Object} evt
	 * @description: This action is triggered when user clicks on `same as send from email` checkbox
	 */
	@action
	onSameAsSendFromEmailChange(evt) {
		const { checked } = evt.target;
		const replyEmail = checked ? this.statusPageModel.get('emailConfig.replyEmail') : '';
		this.statusPageModel.set('settings.reply_email.draft_email', replyEmail);
	}

	/**
	 * @description: This action is triggered to send the verification email
	 */
	@action
	async verifyReplyToEmail() {
		try {
			await this.statusPageModel.verifyReplyToEmail();
			this.initialDraftEmail = this.statusPageModel.get('settings.reply_email.draft_email');
			this.flashMessages.success(this.intl.t('fs.status_page.customization.email.reply_to_email.verification_link_shared'));
		} catch(err) {
			showErrorMessages.call(this, err);
		}
	}


	/**
	 * @description: This action is triggered to resend the verification email
	 */
	@action
	async resendVerificationEmail() {
		try {
			await this.statusPageModel.resendReplyToVerificationEmail();
			this.flashMessages.success(this.intl.t('fs.status_page.customization.email.reply_to_email.verification_link_shared'));
		} catch(err) {
			showErrorMessages.call(this, err);
		}
	}

	/**
	 * @description: This action is triggered to clear the reply to email
	 */
	@action
	clearReplyToEmail() {
		this.statusPageModel.set('settings.reply_email.draft_email', '');
	}

	/**
	 * @description: This action is triggered to get the status of verification of reply to email
	 */
	@action
	async refreshReplyToEmailStatus() {
		try {
			await this.statusPageModel.getReplyToEmailStatus();
			const replyEmail = this.statusPageModel.get('settings.reply_email');
			if(replyEmail.verified_email !== replyEmail.draft_email) {
				this.flashMessages.warning(htmlSafe(this.intl.t('fs.status_page.customization.email.reply_to_email.verification_in_progress', {
					email: replyEmail.verified_email
				})));
			}
			this.initialDraftEmail = replyEmail.draft_email;
		} catch(err) {
			showErrorMessages.call(this, err);
		}
	}
}
