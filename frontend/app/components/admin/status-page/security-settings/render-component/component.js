import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';

import translatePaths from 'freshservice/utils/translate-path-value';
import {
	STATUS_PAGE_TYPE_CONFIRMATION_DETAILS,
	PAGE_TYPE_OPTIONS,
	PAGE_TYPE_LABEL_COMPONENT_PATH
} from 'freshservice/constants/admin/status-page/security-settings';

/**
 * This component is used to render the following fields of the security settings via ember dynamic form:
 * 1. Status page type
 * 2. LoginPolicy
 * 3. IP restrictions
 */
export default class AdminStatusPageSecuritySettingsRenderComponentFormComponent extends Component {
	@service intl;
	@service flashMessages;
	@service router;
	@service currentAccount;

	@reads('args.model') model;

	pageTypeFieldOptions = PAGE_TYPE_LABEL_COMPONENT_PATH;

	@tracked pageTypeOptions;
	@tracked showTypeChangeConfirmation = false;
	@tracked statusPageTypeConfirmationData;

	constructor() {
		super(...arguments);
		this.showTypeChangeConfirmation = false;
		this.pageTypeOptions = translatePaths(PAGE_TYPE_OPTIONS, this.intl);
	}

	get isItomSpAsmEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_asm');
	}

	/**
	 * @description This action is triggered when status page type is selected
	 * @param {Object} model
	 * @param {string} property
	 * @param {boolean} value
	 * @returns
	 */
	@action
	updateStatusPageType(model, property, value) {
		if(this.model.private === value) { //ignore if same option is selected
			return;
		}

		this.statusPageTypeConfirmationData = this.model.private ? STATUS_PAGE_TYPE_CONFIRMATION_DETAILS.TO_PUBLIC : STATUS_PAGE_TYPE_CONFIRMATION_DETAILS.TO_PRIVATE;
		this.showTypeChangeConfirmation = true;
	}

	/**
	 * @description This action is used to save the status page type and routes page to index
	 */
	@action
	async convertStatusPageType() {
		const statusPageType = !this.model.private;

		// Capture only user-modified settings before save.
		// model.save({ onlyPrivate: true }) updates only 'private',
		// but server returns full model, resetting all changes.
		// Re-apply settings changes after save to keep form dirty.
		const pendingSettingsChanges = Object.fromEntries(
			Object.entries(this.model.settings?.changedAttributes() || {})
				.map(([key, [, currentValue]]) => [key, currentValue])
		);

		try {
			this.model.set('private', statusPageType);
			await this.model.save({
				adapterOptions: {
					onlyPrivate: true
				}
			});
			this.flashMessages.success(this.intl.t('fs.status_page.security_settings.update_success'));
		} catch(err) {
			// revert the changes made
			this.model.set('private', !statusPageType);
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		} finally {
			this.showTypeChangeConfirmation = false;
			// Re-apply pending settings changes lost during the private-only save.
			this.model.settings?.setProperties(pendingSettingsChanges);
		}
	}
}