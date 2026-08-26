import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { PORTAL_PREVIEW_TAB_NAME } from 'freshservice/constants/portal-designer';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';

export default class VersionOptionsComponent extends Component {
	@service store;
	@service flashMessages;
	@service intl;
	@service router;
	@service('portal-builder') builder;
	@tracked showResetModal = false;
	@tracked showPublishModal = false;

	@tracked hasUnsavedChanges = !!this.builder.unsavedChanges;
	@tracked portalSettingsIsDirty = false; // Being consumed in modules/portal/src/pages/portals/show/index.tsx

	pageConstants = PAGE_SWITCHER_SECTIONS(this.intl);

	constructor() {
		super(...arguments);
		this.currentModel = this.args.model;

		// In fs-react-mfe, portals/show/index.tsx component access this component and sets portalSettingsIsDirty.
		window.versionOptionsInstance = this;
	}

	get disableSaveButton(){
		return this.builder.currentModel.hasError || !this.hasUnsavedChanges;
	}

	get publishButtonDisabled(){
		return !this.currentModel.publishAllowed; 
	}

	get publishAllDisabled() {
		return this.publishButtonDisabled && !this.portalSettingsIsDirty;
	}

	get supportV1(){
		return this.currentModel.supportV1childPortalTryItOUt; 
	}
	
	get showAPIV1DeprecatedModal(){
		return this.builder.showAPIV1DeprecatedModal; 
	}

	@action
	toggleResetModal(){
		this.showResetModal = !this.showResetModal;
	}

	@action
	togglePublishModal(){
		this.showPublishModal = !this.showPublishModal;
	}

	@action
	closeAPIV1DeprecatedModal() {
		this.builder.toggleAPIV1DeprecatedModal(false);
	}

	@task(function* (){
		yield this.builder.saveDraft();
	}).drop() onSave;

	@task(function* (){
		yield this.currentModel.preview({portal_id: this.currentModel.portal_id}).then(() => {
			let page = (this.pageConstants.PATH_API_CONSTANTS[this.args.page] && this.pageConstants.PATH_API_CONSTANTS[this.args.page].split('.')[1]) || this.args.page;
			let previewUrl = `${this.currentModel.previewUrl}?try_it_out=${this.currentModel.tryItOut}&page=${page}`;
			window.open(previewUrl, PORTAL_PREVIEW_TAB_NAME ); //*Will not be able to reuse the new opened tab if "norefferer noopener" is used.
		});
	}).drop() onPreview;

	@action
	updateHasUnsavedChanges(){
		this.hasUnsavedChanges = !!this.builder.unsavedChanges;
	}

	@action
	openReviewSlider(dd, actionName) {
		dd?.actions?.close();
		this.builder.openReviewSlider(actionName)
	}
	@action
	cancel() {
		this.router.transitionTo('admin.portals.index');
	}

	@action
	delete() {
		this.builder.deletePortalSettings();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		delete window.versionOptionsInstance;
	}
}
