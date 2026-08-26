import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task, all } from 'ember-concurrency';
import ENV from 'freshservice/config/environment';
import PAGE_SWITCHER_SECTIONS from 'freshservice/constants/portal-designer/pages';
import { DESIGNER_PAGES, EDITOR_PAGES, HANDLEBARS_CDN_PATH } from 'freshservice/constants/portal-designer';
import { dynamicImportMirror, dynamicLoadScript } from 'freshservice/utils/portal-designer';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class PortalDesignerLayoutComponent extends Component {
	@service intl;
	@service store;
	@service router;
	@service flashMessages;
	@service currentAccount;
	@service ('portal-builder') builder;
	@service('portal-designer-translations') portalDesignerTranslations;


	@tracked portalVersionModel;
	@tracked isCodeMirrorImported = false;
	@tracked astError = this.astErrorData;
	@tracked activeTab = 'customiser';
	
	pageConstants = PAGE_SWITCHER_SECTIONS(this.intl);

	get isLoading(){
		return !(this.showCodeEditor || this.astError || this.args.isDesignerPage);
	}

	get currentPage(){
		return this.pageConstants.PATH_TRANSLATION_CONSTANTS[this.args.page];
	}

	get astErrorData(){
		let errorData = this.builder.astError;
		if(errorData)
			return {...errorData, pageName: this.pageConstants.PATH_TRANSLATION_CONSTANTS[errorData.page]}

		return null;
	}

	get showCodeEditor() {
    return this.isCodeMirrorImported && !this.loadModelData.isRunning;
  }

	get isMultiplePortalsERM() {
		return this.currentAccount.hasTempFeature('mee_multiple_portals_erm');
	}

	get currentWorkspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	get mainPortalBreadCrumbURL() {
		return this.isMultiplePortalsERM ?
			`/ws/${this.currentWorkspaceId}/a/admin/portals` :
			(this.portalVersionModel.tryPortalDesignerErm ? '/admin/helpdesk-rebranding' : '/account/edit');
	}

	get oldOrNewMSP(){
		return this.currentAccount.hasFeature('msp_plugin') || this.currentAccount.hasFeature('multiple_portals')
	}
	get mainPortalBreadCrumbTitle() {
		let title;
		if (this.isMultiplePortalsERM) {
			if (this.oldOrNewMSP) {
				title = 'fs.portals.list.title_capitalized';
			} else {
				title = 'fs.portals.list.title';
			}
		} else {
			title = 'portal_designer.rebrand_your_helpdesk';
		}
		return this.intl.t(title);
	}

	get childPortalBreadCrumbTitle(){
		return this.isMultiplePortalsERM ? this.intl.t('fs.portals.list.title_capitalized') : this.intl.t('portal_designer.portals');
	}
	get childPortalBreadCrumbURL(){
		return this.isMultiplePortalsERM ? `/ws/${this.currentWorkspaceId}/a/admin/portals` : '/itil/portals';
	}

	get showDesignerSidebar() {
    return this.args.isDesignerPage && !this.astError && !this.loadModelData.isRunning;
  }

	get breadcrumbs() {
		// Original breadcrumb logic when isMultiPortalEnabled is false
		let secondHref, secondTitle;
		if (this.portalVersionModel.mainPortal) {
			secondHref = this.mainPortalBreadCrumbURL;
			secondTitle = this.mainPortalBreadCrumbTitle;
		} else {
			secondHref = this.childPortalBreadCrumbURL;
			secondTitle = this.childPortalBreadCrumbTitle;
		}
		return [
			{
				title: secondTitle,
				testId: secondTitle,
				href: secondHref,
			},
			{
				title: this.portalVersionModel.portalName,
				testId: 'portal-name'
			}
		];
	}

	constructor(){
		super(...arguments);
		this.loadModelData.perform();
	}

	updateServicesWithModel(){
		this.builder.setCurrentModel(this.portalVersionModel);
		this.portalDesignerTranslations.updateDataFromModel();
	}

	@(task(function *(){
		yield dynamicImportMirror(this.flashMessages, this.intl);
	})).restartable() importCodeMirror

	@(task(function *(cdnUrl){
		yield dynamicLoadScript(cdnUrl);
	})).restartable() importHandlebars

	@(task(function *() {

			this.builder.astError && EDITOR_PAGES.includes(this.args.page) && this.builder.resetASTError(); //* Resetting ASTError back to null, as we are managing it in service.

			if(EDITOR_PAGES.includes(this.args.page) && !this.isCodeMirrorImported){
				let tasksToPerform = [this.importCodeMirror.perform()];
				if(!window.Handlebars) tasksToPerform.push(this.importHandlebars.perform(`${ENV.APP.hostURL}${HANDLEBARS_CDN_PATH}`))
				yield all(tasksToPerform);
				this.isCodeMirrorImported = true;
			}

			if(this.builder.currentModel){
				DESIGNER_PAGES.includes(this.args.page) && !this.builder.astError && this.builder.updateASTs(); //* Parse templates to AST only if there are no existing AST Errors;
				return true;
			}

			if(this.builder.currentModel) return true;


			this.portalVersionModel = yield this.store.queryRecord('portal-version', {portal_id: this.args.portalId}).catch((error) => {
				/* eslint-disable no-console */
				console.error(error, 'error fetching portal-version model');
			});

			if(this.portalVersionModel){
				this.updateServicesWithModel();
				DESIGNER_PAGES.includes(this.args.page) && this.builder.updateASTs();
			}

	})).restartable() loadModelData

	@action
	refreshModel(){
		this.loadModelData.perform();
	}

	@action
	updateASTError(){
		this.astError = this.astErrorData;
	}

	@action
	switchTab(page){
		this.activeTab = page;
		// Scroll to top and making the body overflow hidden when the Portal Settings tab is active.
		if(page === 'settings') {
			window.scrollTo(0, 0);
		}
	}

	@action
	eventLifecycleCallback(message, port) {
		if (message.action === LIFECYCLE_EVENTS.componentMounted) {
			this.builder.messagePort = port;
			this.builder.listenToMessages();
		}
	}
}
