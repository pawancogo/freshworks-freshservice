import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { setProperties, set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { getOwner } from '@ember/application';

// Utils
import translatePaths from 'freshservice/utils/translate-path-value';
import { shouldOpenArticleTemplatesModal } from 'freshservice/utils/article-templates';

// constants
import { ARTICLE_TABLE_COLUMNS, DEFAULT_ARTICLE_TABLE_COLUMNS, UNTRANSLATED_ARTICLE_TABLE_COLUMNS, PER_PAGE } from 'freshservice/constants/solutions/article-table';
import { TABLE_CONFIG } from 'freshservice/constants/tickets/table-config';
import { EMPTY_STATE_CONFIG } from 'freshservice/constants/solutions/empty-state';


// let dir = 'asc';
let page = 1;
const EMPTY_CONTENT_IMG = {
  'category': '/a/assets/images/empty-states/empty-box.svg',
  'folder': '/a/assets/images/empty-states/empty-folder.svg',
  'article': '/a/assets/images/empty-states/no-articles.svg'
};


export default class ArticleTableComponent extends Component {
	@service intl;
	@service router;
	@service flashMessages;
	@service store;
	@service solutions;
	@service currentUser;
	@service currentAccount;

	@tracked updateSelectedRowsFn;
	@tracked showNewArticleTemplatesModal = false;


	tablesColumnsConfig  = ARTICLE_TABLE_COLUMNS(this.currentAccount.isSolutionFolderHierarchyAllowed);
  sort                 = null;
	perPage              = PER_PAGE;
	sortBy               = 'created_at';
	articleModel         = null;
	editShowArticleModal = false;
	showArticle          = null;
  allColumns           = translatePaths(this.tablesColumnsConfig, this.intl);
	defaultColumns       = DEFAULT_ARTICLE_TABLE_COLUMNS;
	untranslatedColumns  = UNTRANSLATED_ARTICLE_TABLE_COLUMNS;
	moduleConfig         = {
		module: 'solution',
		modulePlural: 'solutions'
	};
	emptyStatesConfig = EMPTY_STATE_CONFIG;

	dir = this.args.direction;
	pageNumber = this.args.pageNumber;

	get bulkActionsAllowed() {
		return new Boolean(this.entity.meta.managed_by.length && this.articlesCount);
	}

	get model() {
		return this.args.model;
	}

	get entity() {
		return this.model.entities ? this.model.entities : this.model.articles;
	}

	get type() {
		return this.args.type;
	}

	get page() {
		return this.args.pageNumber ? +this.args.pageNumber : +page;
	}

	get filterType() {
		return this.router.currentRoute?.params.filter_type;
	}

	get articlesCount() {
		return this.model.entities ? this.entity.meta.articles_count : this.entity.meta.count;
	}

	get noArticles() {
		if(this.solutions.isDefaultLanguage)
			return this.intl.t(`fs.solutions.${this.type}.no_articles`);
		else
			return this.intl.t('fs.solutions.translations.no_articles', {language: this.solutions.currentLanguage.name});
	}

	get imagePlaceholder() {
		let placeholderPrefix = ''
		if(this.solutions.isDefaultLanguage && ['category', 'folder'].includes(this.type)) {
			placeholderPrefix = `-${this.type}`;
		}
		return { type: `no-articles${placeholderPrefix}`, typeClass: `no-articles${placeholderPrefix}` };
	}

	// TODO_OCTANE: HAD computed
	get isUntranslatedSelected() {
		return this.filterType === 'untranslated' && !this.solutions.isDefaultLanguage;
	}

	get isTranslated() {
		return this.filterType != 'untranslated';
	}

	get emptyImageUrl() {
		return EMPTY_CONTENT_IMG[this.type];
	}

	get columns() {
		let allColumns = this.allColumns.map(col => ({ ...col }));

		this.applySortability(allColumns);

		//getting columns for untranslated filter and other filters
		let columns = (this.isUntranslatedSelected)? this.getUntranslatedColumns(this.untranslatedColumns) : this.getDefaultColumns(this.defaultColumns);

		const canManageArticle = this.entity?.meta.managed_by.length > 0;
		columns = this.hideCheckBoxes(columns, (canManageArticle && this.isSelectAllEnabled));

		return allColumns.filter((column) => columns.includes(column.name));
	}

	get sortColumns() {
		return TABLE_CONFIG.SORT_PARAMS;
	}

	get isSelectAllEnabled() {
		// if agent does not have publish solution privilege select all box should not be shown
		if(this.isUntranslatedSelected) {
			return false;
		} else if(this.currentUser.hasAbility('publish_solution') || this.currentUser.hasAbility('delete_solution')) {
			return this.articlesCount > 0;
		} else {
			return false;
		}
	}

	get rows() {
		return this.entity?.toArray();
	}

	get hasDataRecovery() {
		return this.currentAccount.hasTempFeature('er_solution_soft_delete');
	}

	applySortability(allColumns) {

		allColumns.forEach((column) => {
			if (['status', 'folderName'].includes(column.name)) {
				set(column, 'isSortable', !this.isUntranslatedSelected);
			}

			if (this.args.isStatusFilterApplied && column.name !== 'status') {
				set(column, 'isSortable', false);
			}
		});
	}

	hideCheckBoxes(columns, canManageArticle) {
		if(!canManageArticle) {
			return columns.filter(column => column !== 'isSelected');
		}
		return columns;
	}

	getUntranslatedColumns(columns) {
		if(!this.currentUser.hasAbilities(['manage_solutions'])) {
			return columns.filter(column => column !== 'translateAction');
		}
		return columns;
	}

	getDefaultColumns(columns) {
		//last column differs for primary language and secondary languages
		return columns.concat((this.solutions.isDefaultLanguage)? 'folderName' : 'translatedFolderName');
	}

	loadArticlesBasedOnQueryParams(queryParams){
		let { category_id, folder_id, filter_type } = this.router.currentRoute.params;

		switch(this.router.currentRouteName) {
			case 'solutions.index.categories.folders':
				this.router.transitionTo('solutions.index.categories.folders', category_id, folder_id, queryParams);
				break;

			case 'solutions.index.categories.index':
				this.router.transitionTo('solutions.index.categories.index', category_id, queryParams);
				break;

			default:
				this.router.transitionTo('solutions.index.all_articles', filter_type, queryParams);
		}
	}

	get showEmptyStateOnLoad() {
		return this.solutions.showEmptyStateOnLoad && !this.entity.length;
	}

	@(task(function*(model) {
		yield model.destroyRecord().then(() => {
			setProperties(this, {
				'deleteArticleModal': false,
				'editShowArticleModal': false
			});
			this.flashMessages.success(this.intl.t(
				this.hasDataRecovery ? 'fs.solutions.actions.moved_to_trash.article' : 'fs.solutions.actions.deleted.article'
			));
		}).catch((er) => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			/* eslint-disable no-console */
			console.error(er);
		});
	}).drop()) deleteArticle;

	@(task(function*(articleId) {
		let articleModel = yield this.store.findRecord('article', articleId);
		setProperties(this, {
			articleModel: articleModel,
			editShowArticleModal: true,
			showArticle: true
		});
	}).drop()) updateArticleModel;

	@action
	sortPaginate({ page, dir, sortBy }) {
		setProperties(this, {
			dir: dir,
			sort: sortBy,
			sortBy: sortBy
		});

		// Disabling sort when there are no records
		// When no records are present, table is not rendered, so sorting can never happen
		// if (get(this, 'this.entity.meta.count') === 0) return;

		this.loadArticlesBasedOnQueryParams({
			queryParams: {
				sort_by: this.sort,
				page: page,
				dir: this.dir
			}
		});

	}

	@action
	setPageNav({ page }) {
		this.loadArticlesBasedOnQueryParams({
			queryParams: {
				sort_by: this.sort,
				dir: this.dir,
				page
			}
		});
	}

	@action
	cellClick(row, ev) {
		if(row.url !== null && ev.target.classList.contains('external-article-button')) {
			this.updateArticleModel.perform(row.id);
		}
	}

	@action
	updateModal(...params) {
		//params: modal name and value
		set(this, params[0], params[1]);
	}

	@action
	onBulkDeleteSuccess() {
		this.refresh();
	}

	@action
	refresh() {
		if(this.router.currentRouteName) {
			// refreshing the parent solutions component to show/hide header buttons
			getOwner(this).lookup(`route:solutions`)?.refresh();
			getOwner(this).lookup(`route:${this.router.currentRouteName}`).refresh();
		}
	}

	@action
	onSampleDataLoaded() {
		this.refresh();
	}

	@action
	onCreateArticleClick() {
		if (shouldOpenArticleTemplatesModal(this.currentAccount, this.currentUser, this.solutions)) {
			this.showNewArticleTemplatesModal = true;
			return;
		}

		this.router.transitionTo('solutions.articles.new');
	}

	@action
	toggleNewArticleTemplatesModal() {
		this.showNewArticleTemplatesModal = !this.showNewArticleTemplatesModal;
	}
}
