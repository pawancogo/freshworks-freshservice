import Service, { inject as service } from '@ember/service';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { setProperties, computed } from '@ember/object';
import { isPresent } from '@ember/utils';
import { LANGUAGES } from 'freshservice/constants/common/languages';
import { tracked } from '@glimmer/tracking';
import extendForMSP, {EXTENSION_TYPE} from "freshservice/decorators/extend-for-msp";
import { ARTICLE_TEMPLATES_END_POINT } from 'freshservice/constants/solutions/article-templates';

export default class SolutionsService extends Service {
	@service currentAccount;
	@service currentUser;
	@service store;
	@service intl;
	@service router;
	@service('empty-state') emptyStateService;
	@service('fetch') fetchService;

	@tracked model;
	@tracked selectedCategoryId = '';
	@tracked selectedFolderId = '';
	@tracked defaultLang = null;
	@tracked currentLang = null;
	@tracked supportedLang = [];
	@tracked isFreddyGeneratingTheArticle = false;
	@tracked hasArticleTemplates = null;

	newArticlePrefill = null;

	/**
	 * Fetches article-templates with per_page=1 to cheaply determine whether
	 * any templates exist in the account. The result is cached for the lifetime
	 * of the service so subsequent calls are no-ops.
	 * hasArticleTemplates: null = pending, true = exists, false = none / error
	 */
	loadArticleTemplatesCheck() {
		if (this.hasArticleTemplates!==null) {
			return;
		}

		this.fetchService
			.request(ARTICLE_TEMPLATES_END_POINT + '?per_page=1')
			.then((result) => {
				this.hasArticleTemplates = Boolean(result?.article_templates?.length);
			})
			.catch(() => {
				this.hasArticleTemplates = false;
			});
	}

	setNewArticlePrefill({ title, description, templateId }) {
		this.newArticlePrefill = { title, description, templateId };
	}

	consumeNewArticlePrefill() {
		const prefill = this.newArticlePrefill;
		this.newArticlePrefill = null;
		return prefill;
	}

	get hasManageAccess() {
		const userGroups = this.currentUser.userData.groups || [];
		const manageGroups = this.manageByGroupIds || [];
		return userGroups.filter(group => manageGroups.includes(group));
	}

	@computed('hasManageAccess.length', 'manageByGroupIds.length', 'model', 'selectedFolderId')
	get agentHasPermission() {
		// All Groups || Managed by Groups || Global Solutions Scope
		return (
			(this.manageByGroupIds.length === 0)
			|| this.hasManageAccess.length
			|| (this.currentUser.hasGlobalAbilities('publish_solution', this.model) || this.currentUser.hasGlobalAbilities('delete_solution', this.model) || this.currentUser.hasGlobalAbilities('manage_solutions', this.model))
		);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get hasEditPrivilege() {
		return this.currentUser.hasScopedAbilities(['publish_solution'], this.model);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get hasDeletePrivilege() {
		return this.currentUser.hasScopedAbilities(['delete_solution'], this.model);
	}

	@computed('model.folder.manageByGroupIds', 'model')
	get manageByGroupIds() {
		if (this.model && this.model.folder && this.model.folder.get('manageByGroupIds')?.length) {
			return this.model.folder.get('manageByGroupIds').map(group => group.id);
		}
		return [];
	}

	// language hash
	get currentLanguage() {
		return LANGUAGES.find(({ code }) => code === this.currentLang);
	}

	get defaultLanguage() {
		return LANGUAGES.find(({ code }) => code === this.defaultLang);
	}

	get supportedLanguages() {
		return LANGUAGES.filter(({ code }) => this.supportedLang.includes(code));
	}

	get accountLanguages() {
		let supportedLanguages = this.supportedLanguages.map((language) => this.mapper(language)).sort((lang1, lang2) => lang1.name.localeCompare(lang2.name));
		let defaultLanguages = [this.defaultLanguage].map((language) => this.mapper(language));
		supportedLanguages.unshift(defaultLanguages[0]);
		return supportedLanguages;
	}

	get hasMultiLingual() {
		return this.currentAccount.hasFeature('kbase_multilingual') && isPresent(this.supportedLang);
	}

	get isDefaultLanguage() {
		return this.currentLanguage?.id === this.defaultLanguage?.id;
	}

	get isNotDefaultLanguage() {
		return this.hasMultiLingual && !this.isDefaultLanguage
	}

	get hasArticleLifeCycle() {
		return this.currentAccount.hasTempFeature('mee_article_lifecycle');
	}

	/**
	 * Function: showEmptyStateOnLoad
	 * Condition to show empty states module
	 * If user has manage access for the module
	 * If user is in trial period
	 * If single workspace mode
	 * If module has data loaded(this will be handled in the component)
	 * Show empty state only for all articles route
	 */
	@computed('canShowEmptyState', 'router.{currentRoute.params.filter_type,currentRouteName,currentRoute.queryParams.status,currentRoute.queryParams.review_status}', 'hasArticleLifeCycle')
	get showEmptyStateOnLoad() {

		if (!this.hasArticleLifeCycle) {
			return this.canShowEmptyState &&
				this.router.currentRouteName === 'solutions.index.all_articles' &&
				this.router.currentRoute?.params?.filter_type === 'all_articles';
		}

		const noArticleStatusFilterApplied = !this.router.currentRoute?.queryParams?.status && !this.router.currentRoute?.queryParams?.review_status;
		return this.canShowEmptyState &&
			this.router.currentRouteName === 'solutions.index.all_articles' &&
			this.router.currentRoute?.params?.filter_type === 'all_articles' &&
			noArticleStatusFilterApplied;
	}
	@computed('emptyStateService.shouldShowEmptyState')
	get canShowEmptyState() {
		return this.currentUser.hasAbilities(['manage_solutions', 'publish_solution']) &&
			this.emptyStateService.shouldShowEmptyState;
	}

	mapper(language) {
		setProperties(language, {
			label: language.name,
			icon: language.code
		});
		return language;
	}

	setCurrentRelationship(paramsFor) {
		let categoryView = paramsFor('solutions.index.categories.index');
		let folderView = paramsFor('solutions.index.categories.folders');
		this.selectedCategoryId = folderView.category_id || categoryView.category_id;
		this.selectedFolderId = folderView.folder_id || '';
	}

	async loadBreadCrumbs(model, queryParams) {
		const isFolderModel = (model.constructor.modelName === 'folder');
		const parentFolderId = isFolderModel ? (model.parentId || model.id) : model.folderId;
		const currFolder = this.store.peekRecord('folder', parentFolderId) || await this.store.findRecord('folder', parentFolderId);
		const category = this.store.peekRecord('category', currFolder.categoryId);
		const ignoreParentPath = parentFolderId === model.id;

		if (!ignoreParentPath) {
			const parentPath = await currFolder.getParentFolders();
			this.store.pushPayload(parentPath);
		}

		let breadcrumbs = [
			{
				title: this.intl.t('fs.solutions.alias_name'),
				testId: 'soln-home',
				linkToPjax: {
					transitionTo: {
						name: 'solutions.index.all_articles',
						models: 'all_articles',
						options: queryParams
					}
				}
			},
			{
				title: category.displayName,
				testId: `category-${category.id}`,
				linkToPjax: {
					transitionTo: {
						name: 'solutions.index.categories',
						models: [category.id]
					}
				}
			}
		];

		if (!ignoreParentPath) {
			breadcrumbs = [...breadcrumbs, ...this.getBreadCrumbs(currFolder, category, queryParams)];
		}
		//To handle new Article breadcrumb
		if (isFolderModel || !model.isNew) {
			breadcrumbs.push({ title: model.title, testId: 'folder-last' });
		}

		return breadcrumbs;
	}

	getBreadCrumbs(folderRecord, category, queryParams) {

		let breadCrumbs = [];

		const recursiveFindParent = (_folder) => {
			if (!_folder.get('displayName')) {
				return;
			}

			breadCrumbs.unshift({
				title: _folder.get('displayName'),
				testId: `folder-${_folder.get('id')}`,
				linkToPjax: {
					transitionTo: {
						name: 'solutions.index.categories.folders',
						models: [category.id, _folder.get('id')],
						...(queryParams && { options: queryParams })
					}
				}
			});
			recursiveFindParent(_folder.get('parent'));
		}

		recursiveFindParent(folderRecord);
		return breadCrumbs;
	}

	/**
	 * Creates a clone of the given article
	 * @param {ArticleModel} originalArticle - The article to clone
	 * @returns {Promise<ArticleModel>} - The newly created (unsaved) article record
	 */
	async cloneArticle(originalArticle) {
		const newArticle = await originalArticle.copy(true, {
			overwrite: {
				title: `${this.intl.t('fs.common.copy_of')} ${originalArticle.title}`,
				status: 1, // Draft status
			}
		});

		// Manually link original attachments so the backend receives their IDs
		newArticle.set('attachments', originalArticle.get('attachments'));

		return newArticle;
	}
}
