import { inject as service } from '@ember/service';
import Component from '@glimmer/component';
import { action } from '@ember/object';
import { storageFor } from 'ember-local-storage';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

const PRIMARY_FILTER_TYPES = ['all_articles', 'drafts', 'published'];
const SECONDARY_FILTER_TYPES = ['untranslated', 'all_articles', 'drafts', 'published', 'outdated'];

export default class TableHeader extends Component {
	@service router;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service solutions;
	@service store;
	@service fetch;
	@service flashMessages;
	@tracked workspaceListItems;

	constructor() {
		super(...arguments);
		this.workspaceListItems = [];
		if (this.currentAccount.hasFeature('multiple_portals_itsm') && this.currentAccount.hasTempFeature('esm_multiple_portals_itsm') && !this.isMspAccount) {
			this.fetchWorkspaceListItems.perform();
		}
	}

	@storageFor('solutions/article-generation') articleStorage;

	get model() {
		return this.args.model;
	}

	/** Present for category/folder article lists; absent for all-articles tab. */
	get entities() {
		return this.model?.entities;
	}

	get entitiesMeta() {
		return this.entities?.meta;
	}

	get filterTypes() {
		return this.solutions.isDefaultLanguage ? PRIMARY_FILTER_TYPES : SECONDARY_FILTER_TYPES;
	}

	get isMspAccount() {
		return this.currentAccount.msp || this.currentAccount.hasFeature('msp_plugin');
	}

	get solutionLanguageName() {
		return this.solutions.hasMultiLingual ? this.solutions.currentLanguage?.name : '';
	}

	get entitiesCount() {
		if (this.entitiesMeta) {
			return this.entitiesMeta.articles_count;
		}
		return this.model.articles.meta.count;
	}

	get folderCount() {
		return this.entitiesMeta?.folders_count;
	}

	get appliedFilter() {
		return this.router.currentRoute ? this.router.currentRoute.params.filter_type : '';
	}
	get urlQueryParams() {
		return this.router.currentRoute?.queryParams || {};
	}

	get filterDropdownTitle() {
		if (this.solutions.hasMultiLingual) {
			return this.intl.t(`fs.solutions.article.filters.${this.appliedFilter}`, { language: this.solutions.currentLanguage?.name });
		} else {
			return this.intl.t(`fs.common.${this.appliedFilter}`);
		}
	}

	get showWsInfoBanner() {
		if (this.articleStorage.get('hideWsInfoArticle')) {
			return false;
		}
		const workspaceId = this.model.category
			? this.model.category.workspaceId
			: this.model.folder.workspaceId;
		if (workspaceId) {
			const workspaceState = this.store.peekRecord('workspace', workspaceId)?.state;
			return workspaceState === 'draft';
		}
		return false;
	}

	@(task(function* () {
		try {
			yield this.fetch.request('workspaces?include_support_portals=true', { method: 'GET' }).then((response) => {
				this.store.pushPayload({'workspaces': response.workspaces});
				this.workspaceListItems = this.store.peekAll('workspace').map(workspace => ({
					id: Number(workspace.id),
					supportPortals: workspace.supportPortals
				}));
			});
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) fetchWorkspaceListItems;

	@action
	closeDropdown(dropdown) {
		dropdown.actions.close();
	}

	@action
	closeWsInfoBanner() {
		this.articleStorage.set('hideWsInfoArticle', 'true');
	}
}
