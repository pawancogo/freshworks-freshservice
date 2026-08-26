import Component from '@glimmer/component';

import { isEmpty } from '@ember/utils';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { computed } from '@ember/object';
import { debounce } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { underscore } from '@ember/string';

import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { PCR_MODULES, PCR_DEFAULT_VIEW_STRINGS, USE_VIEW_NAMES_FOR_MODULES } from 'freshservice/constants/module-view';

import AllyUtils from 'freshservice/utils/ally-utils';

export default class UiComponentsCommonModuleViewList extends Component {
	config = this.args.config;
	viewRoute = this.args.config.viewRoute;
	queryParams = this.args.config.queryParams;
	noQueryParamsInUrl = this.args.config.noQueryParamsInUrl;
	skipList = [];

	// component arugments
	searchEnabled = isEmpty(this.args.searchEnabled) ? true : this.args.searchEnabled;
	allowStarredViews = isEmpty(this.args.allowStarredViews) ? true : this.args.allowStarredViews;

	@service intl;
	@service fetch;
	@service store;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	@tracked searchTerm = '';
	@tracked loadedViews = false;

	// loaded views from API
	@tracked moduleViews = [];

	// passed from parent
	@tracked selectedView = this.args.selectedView || {};
	// consumed from curent user API
	@tracked starredViews = this.currentUser.getStarredViews(underscore(this.config.module)) || [];

	@computed('selectedView.{queryHash,advancedQueryHash}')
	get canSaveModifiedView() {
		return this.selectedView.hasDirtyAttributes && !this.args.saveSkippedViews.includes(this.selectedView.id);
	}

	get renderViews() {
		let views = { starred: [], all: [] };

		if(!this.moduleViews.length) return views;

		this.moduleViews.forEach(view => {
			if(isEmpty(this.searchTerm) || view.name.toLowerCase().includes(this.searchTerm.toLowerCase())) {

				if(this.starredViews.includes(view.id)) {
					views.starred.push(view);
				} else {
					view.default ? views.all.push(view) : views.all.unshift(view);
				}
			}
		});

		return views;
	}

	get viewPrefix() {
		if(this.config.useTranslationForDefaultView && this.config.module === 'workspace') {
			return this.intl.t(`fs.common.module_views.${this.config.module}.module_name`);
		}

		let moduleName = this.intl.moduleName(this.config.module, { capital: true, plural: true });
		if(this.config.moduleHasKanbanBoard) {
			return moduleName + ' ' + this.intl.t('fs.common.list');
		} else {
			return moduleName;
		}
	}

	handleError(e) {
		const status = +e?.errors?.[0]?.status;
		if(status === HTTP_STATUS_CODES.Forbidden || status === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@(task(function* (dataLoaded = false, filtersListLoaded = false) {
		if(filtersListLoaded) {
			this.moduleViews = this.store.peekAll(this.config.moduleViewModel);
		} else if(dataLoaded) {
			yield this.store.query(this.config.moduleViewModel, {})
			.then((moduleViews) => {
				this.moduleViews = moduleViews;
				this.args.filtersListCallback();
			})
			.catch(this.handleError.bind(this));
		}
	}).drop())
	fetchModuleViewList;

	@action
	resetSearchViews(e) {
		if (e && typeof e.preventDefault === 'function') {
			e.preventDefault();
			e.stopPropagation();
		}
		this.searchTerm = '';
		// Also clear the input field value
		const searchInput = document.getElementById('search-view-input');
		if (searchInput) {
			searchInput.value = '';
		}
	}

	@action
	searchViews(e) {
		//eslint-disable-next-line
		debounce(this, () => (this.searchTerm = e.target.value), 300);
	}

	@action
	updateViews() {
		this.moduleViews = this.store.peekAll(this.config.moduleViewModel);
	}

	@action
	async starView(view, e) {
		e.preventDefault();

		await view.star()
		.then((starredViews) => {
			this.currentUser.setStarredViews(starredViews, underscore(this.config.module));
			this.starredViews = this.currentUser.getStarredViews(underscore(this.config.module));

			this.flashMessages.success(this.intl.t('fs.common.module_views.starred'));
		})
		.catch(this.handleError.bind(this));
	}

	@action
	async unStarView(view, e) {
		e.preventDefault();
		e.stopPropagation();

		await view.unstar()
		.then((starredViews) => {
			this.currentUser.setStarredViews(starredViews, underscore(this.config.module));
			this.starredViews = this.currentUser.getStarredViews(underscore(this.config.module));

			this.flashMessages.success(this.intl.t('fs.common.module_views.unstarred'));
		})
		.catch(this.handleError.bind(this));
	}

	@action
	onViewChange(viewId) {
		this.selectedView = this.store.peekRecord(this.config.moduleViewModel, viewId);
	}

	@action
	reloadView(closeMenu, view, e) {
		// prevent the default behaviour of linktopjax
		e.preventDefault();
		e.stopPropagation();

		// remove queryHash if view is dirty
		if(this.selectedView.hasDirtyAttributes) this.selectedView.rollbackAttributes();

		// reset query params when view is changed, or same view is clicked
		this.args.callback('reset', view);

		closeMenu(true);
		AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.selected_view_loading'));
	}

	@action
	checkDefaultView(view) {
		let defaultModuleName = this.config.module;

		if (USE_VIEW_NAMES_FOR_MODULES.includes(defaultModuleName)) {
			return view.name;
		}

		if((PCR_MODULES.includes(defaultModuleName) && PCR_DEFAULT_VIEW_STRINGS.includes(view.id)) || this.config.useTranslationForDefaultView) {
			return this.intl.t(`fs.common.module_views.${defaultModuleName}.${view.id}`);
		}
		if (view.id === 'incidents' || view.id === 'service_requests') {
			defaultModuleName = view.id
		}
		return this.intl.t(`fs.common.module_views.default_views.${view.id}`, {
			module: this.intl.moduleName(defaultModuleName, { capital: true, plural: true })
		});
	}
}
