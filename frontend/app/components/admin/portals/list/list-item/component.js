import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { nativeFormSubmit } from 'freshservice/utils/common';
import { task } from 'ember-concurrency';

export default class AdminPortalsListItem extends Component {
	defaultLogo = 'freshservice';
	@reads('args.portal') portal;
	@reads('args.totalPortals') totalPortals;

	@tracked canShowDeleteModal = false;
	@tracked disableDeleteSubmit = false;

	@service flashMessages;
	@service intl;
	@service currentAccount;
	@service router;
	@service fetch;

	get canDelete() {
		return !this.portal.mainPortal;
	}

	get portalUrl() {
		if (this.portal.mainPortal) {
			return this.portal.portalUrl ? this.portal.portalUrl : `https://${this.currentAccount.full_domain}`;
		}
		return this.portal.portalUrl;
	}

	get isCloneDisabled() {
		return this.totalPortals === this.currentAccount.maxWorkspacesLimit;
	}

	get isMspAccount() {
		return this.currentAccount.msp;
	}

	get showItsmCTA() {
		return this.isItsmMultiportalEnabled && !this.isMspAccount && !this.currentAccount.hasFeature('msp_plugin');
	}

	get isItsmMultiportalEnabled() {
		return this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && this.currentAccount.hasFeature('multiple_portals_itsm');
	}

	get portalSettingsUrl() {
		if(this.isItsmMultiportalEnabled && !this.currentAccount.hasFeature('msp_plugin') && !this.isMspAccount){
			if (this.portal.portalDesigner) {
				return this.router.urlFor('portal-customise.index',this.portal.id);
			}
			return `/admin/portal/${this.portal.id}/template#portal-settings`;
		}
		return `/itil/portals/${this.portal.id}/edit` 
	}
	
	@task(function* () {
		try {
			const response = yield this.fetch.request(
				`/portals/${this.portal.id}/clone`,
				{ method: 'POST' }
			);
			const portalId = response.portal?.id;

			if (!portalId) {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				return;
			}

			this.portal.portalDesigner ? 
				this.router.transitionTo('portal-customise.index', portalId) : 
				window.location.assign(`/admin/portal/${portalId}/template#portal-settings`);

			this.flashMessages.success(this.intl.t('fs.portals.clone.success'));
		} catch (err) {
			const msg = err?.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(msg);
		}
	}).drop() clonePortal;

	@action
	onError() {
		this.canShowDeleteModal = false;
	}

	@action
	onPortalDelete() {
		this.canShowDeleteModal = true;
	}

	@action
	async onDelete() {
		this.disableDeleteSubmit = true;

		/**
		 * Here mimicking form submission for delete request
		 * as from BE they have not created api for portal deletion
		 * and using conventional method to have form submission
		*/
		const payload = {
			authenticity_token: this.currentAccount.getCsrfToken(),
			_method: 'DELETE'
		}
		const endpoint = `/itil/portals/${this.portal.id}`
		nativeFormSubmit(endpoint, 'POST', payload);
	}
}