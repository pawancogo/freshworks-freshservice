import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { DESIGNER_PAGES, EDITOR_PAGES, HOME_PAGE_DESIGNER, PENDING_APPROVALS } from 'freshservice/constants/portal-designer';
export default class DesignerRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service('portal-builder') builder;
	@service cookies;

	get hasMultiPortalTempFlag() {
		return this.currentAccount.hasTempFeature('esm_multiple_portals_itsm')
	}

	hasAccess(transition) {
		if(!(this.currentAccount.hasFeature('layout_customization') && this.currentUser.hasAbility('admin_tasks'))) {
			return false;
		}

		const pageFeatureMap = new Map([
			[PENDING_APPROVALS, 'approval_page_customization'],
			[HOME_PAGE_DESIGNER, 'home_page_designer']
		]);

		const page = transition.to.params.page;
		const featureRequired = pageFeatureMap.get(page);

		if (featureRequired && !this.currentAccount.hasFeature(featureRequired)) {
			return false;
		}
		return true;
	}

	beforeUnloadListener = (event) => {
		if (this.builder.unsavedChanges) {
			// Cancel the event
			event.preventDefault();
			// Chrome requires returnValue to be set
			event.returnValue = '';
		}
		return true;
	}

	activate() {
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	@action
	willTransition(transition) {
		let settingsTabDirty = window.versionOptionsInstance.portalSettingsIsDirty;
		if (!this.hasMultiPortalTempFlag) {
			return true;
		}

		if (!settingsTabDirty && !this.builder.unsavedChanges) {
			return true;
		}

		if (transition.to.name.includes('portal-customise.designer')) {
			return true;
		}
		
		if (confirm(this.intl.t('fs.form.unsaved_changes_warning.description'))) {
			return true;
		}
		transition.abort();
	}

	deactivate() {
		document.body.classList.remove('portal-designer-global-override');
		window.removeEventListener('beforeunload', this.beforeUnloadListener);
	}

	_getShowTabUI(transition) {
		const isItsm = this.currentAccount.mode === 'itsm' && !this.currentAccount.hasFeature('msp_plugin');
		const isTryingOut = transition?.to?.queryParams?.tryingOut === 'true';
		return this.hasMultiPortalTempFlag && isItsm && !isTryingOut;
	}

	model({ page }, transition){

		if(!DESIGNER_PAGES.includes(page) && !EDITOR_PAGES.includes(page)){
			this.transitionTo('/not-found');
			return;
		}

		let { portalId } = this.modelFor('portal-customise');
		return {
			isDesignerPage: DESIGNER_PAGES.includes(page),
			portalId,
			page,
			showTabUI: this._getShowTabUI(transition)
		};
	}

	beforeModel(transition) {
		!this._getShowTabUI(transition) && document.body.classList.add('portal-designer-global-override');
		if (this.hasAccess(transition)) return;

		document.body.classList.remove('portal-designer-global-override');
		transition.abort();
		this.transitionTo('dashboard.index');
		this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
	}
}
