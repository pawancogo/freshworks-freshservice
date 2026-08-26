import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { htmlSafe } from '@ember/template';
import InfinityModel from 'ember-infinity/lib/infinity-model';
import { handleException } from 'freshservice/utils/roles-utils';
import { run } from '@ember/runloop';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { NATIVE_APP, MKP_ROUTE_URLS } from 'freshservice/constants/admin/document-templates/esign-settings';
import { workspaceIdFromUrl } from 'freshservice/utils/document-template';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(data) {
		this.canLoadMore = data.meta?.has_next;
	}
});

const ACTIVE_STATE = 'active', INACTIVE_STATE = 'inactive';
export default class AdminDocumentTemplatesListComponent extends Component {
	wsUrlPrefix = null;
	@service fetch;
	@service router;
	@service infinity;
	@service intl;
	@service flashMessages;
	@service store;
	@service ('document-templates') documentTemplatesService;
	
	nativeEsignApp = NATIVE_APP;
	currentWorkspaceId = workspaceIdFromUrl();

	@tracked documentTemplates = [];
	@tracked showDeleteTemplateModal = false;
	@tracked showStatusChangeConfirmation = false;
	@tracked selectedTemplate;
	@tracked templateToDelete;
	@tracked status;
	@tracked showLinkedServiceItemsModal;
	@tracked linkedServiceItemsModalTriggerId;
	@tracked esignApps = [];
	@tracked disabledApps = [];

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.module_admin.document_templates.page_title"),
				testId: "breadcrumb-title"
			}
		];
    }

	get appDisabledBannerText() {
		if (this.disabledApps.length > 1) {
			return this.intl.t('fs.module_admin.document_templates.app_disabled_multiple', {
				app_names: this.disabledApps.slice(0, this.disabledApps.length - 1).map(app => app.name).join(', '),
				app_name: this.disabledApps[this.disabledApps.length - 1].name,
				attrs: `rel="noopener noreferrer" target="_blank" href="${MKP_ROUTE_URLS.MANAGE_APPS}"`
			});
		} else {
			return this.intl.t('fs.module_admin.document_templates.app_disabled_single', {
				app_name: this.disabledApps[0].name,
				attrs: `rel="noopener noreferrer" target="_blank" href="${MKP_ROUTE_URLS.MANAGE_APPS}"`
			});
		}
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	constructor() {
		super(...arguments);
		this.loadEsignApps.perform();
		this.loadTemplates.perform();
		this.wsUrlPrefix = workspaceUrlPrefix();
		this.sampleFileUrl = `${this.fetch.host}/${this.wsUrlPrefix}admin/document_templates/download-sample-file`;
	}

	@(task(function* () {
		yield this.store.findAll('esign-app').then((esignApps) => {
			this.esignApps = esignApps.toArray();
			this.disabledApps = this.esignApps.filter(app => app.installedAppId && app.isDisabled);
		}).catch((e) => {
			handleException({
				errors: e?.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
		});
	})) loadEsignApps;


	@(task(function * () {
		this.documentTemplates = yield this.infinity.model('document-template', {
            include: 'service_items_count,first_service_item'
        }, ExtendedInfinityModel);
	})) loadTemplates;

	@action
	loadMoreTemplates(documentTemplates) {
		if(documentTemplates.canLoadMore) this.infinity.infinityLoad(documentTemplates);
	}

	@action
	toggleTemplateState() {
		let template = this.selectedTemplate, status = this.status;
		template.set('state', status ? ACTIVE_STATE : INACTIVE_STATE )
		template.save().then(() => {
			this.flashMessages.success(this.intl.t(`fs.module_admin.document_templates.${status ? 'enable_success' : 'disable_success'}`));
		}).catch(e => {
			handleException({
				errors: e.errors || [],
				fallbackLocaleKey: 'fs.documentTemplates.delete_failure_message',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
			// Reset the status on failure to update
			this.selectedTemplate.rollbackAttributes();
			this.actions.cancelStatusChange.call(this);
		}).finally(() => {
			this.showStatusChangeConfirmation = false;
		});
	}

	// We show the confirmaton modal only on disabling the template
	@action
	confirmStatusChange(template, status) {
		this.status = status;
		this.selectedTemplate = template;
		if (!status) {
			this.showStatusChangeConfirmation = true;
		} else {
			this.actions.toggleTemplateState.call(this);
		}
	}

	@action
	cancelStatusChange() {
		this.showStatusChangeConfirmation = false;
		this.selectedTemplate.set('refreshToggle', true);
		// Currently we dont have a revert state from the ui-toggle component, hence we have a flag to rerender the toggle dom
		run.later(() => {
			this.selectedTemplate.set('refreshToggle', false);
		}, 50);
	}

	@action
	createTemplate() {
		this.router.transitionTo('admin.document-templates.new');
	}

	@action
	showDeleteRoleConfirmModal(template) {
		this.templateToDelete = template;
		this.showDeleteTemplateModal = true;
	}

	@action
	deleteTemplate() {
		this.showDeleteTemplateModal = false;
		this.templateToDelete.deleteRecord();
		this.templateToDelete.save().then(() => {
			this.documentTemplates = this.documentTemplates.filter(template => +template.id !== +this.templateToDelete.id);
			this.flashMessages.success(htmlSafe(this.intl.t('fs.module_admin.document_templates.template_delete_success', {template_name: this.templateToDelete.name})));
		}).catch(e => {
			handleException({
				errors: e.errors || [],
				fallbackLocaleKey: 'fs.errors.something_went_wrong_contact_support',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
			this.templateToDelete.rollbackAttributes();
		});
	}

	@action
	onClickLinkedServiceItemsCount(template, event) {
		this.showLinkedServiceItemsModal = true;
		this.selectedTemplate = template;
		this.linkedServiceItemsModalTriggerId = `#${event.target.id}`;
	}

	@action onCloseLinkedServiceItemsModal() {
		this.showLinkedServiceItemsModal = false;
		this.selectedTemplate = null;
		this.linkedServiceItemsModalTriggerId = null;
	}

}
