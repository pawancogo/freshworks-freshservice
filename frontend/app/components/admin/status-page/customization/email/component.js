import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { alias, reads } from 'macro-decorators';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import translatePaths from 'freshservice/utils/translate-path-value';
import { EMAIL_FORM_SCHEMA, EMAIL_CONFIGS_QUERY_HASH } from 'freshservice/constants/admin/status-page/customization/email';
import { showErrorMessages, transitionToStatusPageRoute } from 'freshservice/utils/modules/status-page/common';
import { getReplyToEmailValidations } from 'freshservice/utils/modules/status-page/validations';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
export default class AdminStatusPageCustomizationEmailComponent extends Component {
	formSchema;
	emailConfigs;
	hintConfig;
	sendFromEmailFieldConfig;

	@service currentAccount;
	@service currentUser;
	@service intl;
	@service store;
	@service flashMessages;
	@service router;

	@alias('args.model') statusPageModel;

	@tracked initialEmailConfigId;
	@tracked showCancelDialog = false;
	@tracked emailConfigsSet = new Set();
	@reads('router.currentRoute.name') currentRouteName;

	constructor() {
		super(...arguments);
		this.initialEmailConfigId = this.statusPageModel.get('emailConfig.id');
		this.setFormSchema();
		this.setHintConfig();
		this.setEmailConfigAndReplyToEmailFieldOptions.perform();
		this.statusPageModel.reopen(getReplyToEmailValidations());
		this.router.on('routeWillChange', this, this.handlePageTransition);
	}

	get isEmailConfigDirty() {
		return this.statusPageModel.get('emailConfig.id') !== this.initialEmailConfigId;
	}

	get isFormDirty() {
		return this.statusPageModel.hasDirtyAttributes || this.isEmailConfigDirty;
	}

	/**
	 * Handles the transition of the page
	 * @param {Object} transition
	 */
	handlePageTransition(transition) {
    if(this.transitionRoute) {
      return true;
    }
    else if(transition.from?.name != transition.to?.name
        && this.isFormDirty) {
      this.showCancelDialog = true;
      this.transitionRoute = transition.to.name;
      transition.abort();
    }
  }

	isDefaultEmailAddress(email) {
		return this.emailConfigsSet.has(email);
	}

	getDomainName(email) {
		return email?.split('@')[1];
	}

	setFormSchema() {
		const emailFields = EMAIL_FORM_SCHEMA.fields.map((field) => ({ ...field }));
		this.formSchema = translatePaths({ ...EMAIL_FORM_SCHEMA, fields: emailFields }, this.intl);
		const replyToEmailAddressField = this.formSchema.fields.find((field) => field.name === 'replyToEmailAddress');
		replyToEmailAddressField.fieldOptions.isDefaultEmailAddress = this.isDefaultEmailAddress.bind(this);
		this.sendFromEmailFieldConfig = this.formSchema.fields.find((field) => field.name === 'emailConfigId');
	}

	/**
	 * This method is used to set the hint configuration for the sendFrom email id field
	 * based on the user's permission
	 */
	setHintConfig() {
		if(this.currentUser.hasAbility('manage_agents', this.currentAccount.currentWorkspaceId)) {
			this.hintConfig = {
				emailConfigId: 'ui-components/form-fields/link-hint' // hint for `sendFrom` email id - field
			};
			const href = `/ws/${this.currentAccount.currentWorkspaceId}/admin/email_configs`;
			set(this.sendFromEmailFieldConfig, 'hint', {
				text: this.intl.t('fs.status_page.customization.email.send_email.add_new_email'),
				iconClass: 'ember-svg size-12',
				href
			});
		}
	}

	/**
	 * This task is used to fetch the email configurations for the workspace
	 * and set the choices for the sendFrom email id field
	 */
	@task(function* () {
		this.emailConfigs = yield this.store.query('email-config', {
			workspace_id: this.currentAccount.currentWorkspaceId,
			query_hash: EMAIL_CONFIGS_QUERY_HASH
		});
		set(this.sendFromEmailFieldConfig, 'getChoices', this.emailConfigs);
		this.emailConfigs.forEach((emailConfig) => {
			this.emailConfigsSet.add(`noreply@${this.getDomainName(emailConfig.replyEmail)}`);
		});
		this.emailConfigsSet.add(this.statusPageModel.get('emailConfig.replyEmail'));
	}).drop() setEmailConfigAndReplyToEmailFieldOptions;

	/**
	 *
	 * This action is triggered to update the email details - customization form
	 */
	@action
	async updateStatusPage() {
		try {
			let { validations } = this.statusPageModel;
			if (validations.isValid && this.isFormDirty) {
				const replyToEmail = this.statusPageModel.get('settings.reply_email.draft_email');
				const verifiedEmail = this.statusPageModel.get('settings.reply_email.verified_email');
				await this.statusPageModel.save({
					adapterOptions: {
						excludeComponents: true,
						statusPageUpdate: true
					}
				});
				this.initialEmailConfigId = this.statusPageModel.get('emailConfig.id');
				// show custom message if replyTo email is missing
				const messageKey = !replyToEmail ? 'fs.status_page.customization.email.reply_to_email.email_missing' : 'fs.status_page.update_success';
				this.flashMessages.success(this.intl.t(messageKey, { email: verifiedEmail }));
			}
		} catch(err) {
			showErrorMessages.call(this, err);
		}
	}

	@action
	onFormUpdate(model, field, value) {
		if(field === 'emailConfigId' && this.emailConfigs) {
			const sendFromEmail = this.emailConfigs.findBy('id', value).get('replyEmail');
			const replyToEmail = this.statusPageModel.get('settings.reply_email.draft_email');
			const previousSendFromEmail = this.statusPageModel.get('emailConfig.replyEmail');
			this.emailConfigsSet.delete(previousSendFromEmail);
			this.emailConfigsSet.add(sendFromEmail);
			//if replyTo contains noreply(default) in the email, then update the replyTo email with the domain of the latest sendFrom email
			if(replyToEmail.includes('noreply') && this.emailConfigsSet.has(replyToEmail)) {
				this.statusPageModel.set('settings.reply_email.draft_email', `noreply@${this.getDomainName(sendFromEmail)}`);
			}
		}
		model.set(field, value);
	}

	/**
	 * This action is triggered when user clicks on discard change button
	 */
  @action
  onDiscardChanges() {
    this.showCancelDialog = false;
		this.statusPageModel.rollbackAttributes();

		// rollback emailConfig
		if(this.isEmailConfigDirty) {
			this.statusPageModel.set('emailConfig', this.emailConfigs.findBy('id', this.initialEmailConfigId));
		}
		this.router.transitionTo(this.transitionRoute);
  }

	/**
	 * @description This action is triggered to cancel the transition to the index page
	 */
	@action
	cancelTransition() {
		this.transitionRoute = null;
	}

	/**
	 * @description This action is triggered to set the transition to open the confirmation pop-up
	 */
	@action
	onCancel() {
		transitionToStatusPageRoute(this.router, STATUS_PAGES_ROUTES.MANAGE_CONFIG);
	}

	/**
	 * This method is used to rollback any changes in the status page model
	 * and cancel the routeWillChange event
	 */
	willDestroy() {
		super.willDestroy(...arguments);
    this.router.off('routeWillChange', this, this.handlePageTransition);
	}
}
