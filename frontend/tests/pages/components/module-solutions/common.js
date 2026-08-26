import { clickable, isVisible, create, count, visitable, fillable, collection, text, triggerable, hasClass, isPresent } from 'ember-cli-page-object';

export default create({
	url: {
		newArticle: '/solutions/articles/new',
		allArticles: '/solutions/articles/filters/all_articles',
		approvals: '/solutions/approvals',
		insights: '/solutions/insights',
		knowledgeInsights: '/knowledge-insights',
		showPage: (id) => `/solutions/articles/${id}`,
		editPage: (id) => `/solutions/articles/${id}/edit`,
		categoryIndex: (categoryId) => `/solutions/categories/${categoryId}`,
		categoryFolderIndex: (categoryId, folderId) => `/solutions/categories/${categoryId}/folders/${folderId}`,
		trash: '/solutions/trash'
	},

	getRange(entities, propertyName) {
		const range = entities.map(entity => entity[propertyName]);
		return {
			min: Math.max.apply(Math, range),
			max: Math.min.apply(Math, range)
		}
	},
	hasContent: isVisible('.has-content'),
	languageSelection: {
		scope: '.language-selection-dropdown',
		exists: isVisible()
	},
	moduleEntities: count('.solution-modules-dropdown li'),
	categoryTableExists: isVisible('.category-table'),
	folderTableExists: isVisible('.folder-table'),
	cueRefreshNotificationExists: isVisible('.cue-refresh-notification'),
	folderWarningTagExists: isVisible('[data-test-id="folder-warning-tag"]'),
	visitIndexPage: visitable('/solutions/articles'),
	isCreateArticleButtonVisible: isVisible('[data-test-id="create-article-button"]'),
	recommendedCta: {
		scope: '.recommended-cta',
		click: clickable(),
		exists: isVisible()
	},
	freddyCreateArticleBanner	:{
		scope: '[data-test-id="freddy-create-article-banner"]',
		isVisible: isVisible(),
		close: clickable('[data-test-id="close-banner-button"]')
	},
	addNewButton:{
		scope: '[data-test-id="add-new-button"]',
		isGrouped: hasClass('btn-grouped'),
		containsText: text(),
		click: clickable()
	},
	allArticles: {
		visitPage: visitable('/solutions/articles/filters/all_articles'),
	},

	insights: {
		visitPage: visitable('/solutions/insights')
	},

	approvals: {
		visitPage: visitable('/solutions/approvals'),
		assignedCount: count('.awaiting-approvals .ui-list-item'),
		list: collection('.awaiting-approvals .ui-list-item', {
			approve: clickable('button')
		})
	},
	
	knowledgeInsights: {
		visitPage: visitable('/knowledge-insights')
	},

	trash: {
		visitPage: visitable('/solutions/trash'),
	},

	sidebar: {
		exists: isVisible('.page-sidebar'),
		toggle: clickable('[data-test-id="toggle-sidebar-button"]'),

		categories: collection('.category-list .category-header', {
			getFolders() {
				// should perform this only with once active category, otherwise gives wrong results
				return create({
					folders: collection('.folder-list .folder-header')
				});
			}
		}),

		// for checking single category and folder
		hoverCategoryName: triggerable('mouseenter', '[data-test-id="category-drag-item"]'),
		openCategory: clickable('.category-item'),
		categoryName: text('.category'),
		categoryInfoVisible: isVisible('.category-workspace-info'),
		categoryCount: count('.category-item'),
		folderCount: count('.folder-header'),
		activeCategory: text('.category-header.active .category-title'),
		activeFolder: text('.folder-header.active .folder-title')
	},

	table: {
		sortToggleCount: count('[data-test-id="sort-toggle"]'),
		header: collection('.articles-relationship-title span'),
		filterHeader: collection('.articles-filter-dropdown-title span'),
		filterDropdownTitle: {
			scope: '.articles-filter-dropdown-title',
			spanCount: count('span'),
			label: text('span:first-of-type')
		},
		columns: collection('tbody tr', {
			views: text('td', { at: 5 })
		}),
		articlesCount: count('#ember-table-component tbody tr'),
		clickViewColumn: clickable('.cell-article-header-views'),
		clickNextPage: clickable('.pagination__next'),
		clickPrevPage: clickable('.pagination__previous'),
		paginationExists: count('[data-test-id="results-pagination"] nav'),
		selectAll: clickable('.bulk-action-section label'),
		selectAllVisible: isVisible('[data-test-id="solutions-select-all"]'),
		clickFirstArticle: clickable('tbody tr:first-of-type td a'),
		clickFirstExternalArticle: clickable('tbody tr:first-of-type td .external-article-button'),
		emptyStateVisible: isVisible('.empty-state'),
		activePageNo: text('.pagination__link--active'),
		activePageVisible: isVisible('.pagination__link--active'),
		selectArticleCount: collection('.checkbox-cell input'),
		articles: collection('tbody tr', {
			checkBox: clickable('.checkbox-cell input'),
			select: clickable('a[data-test-id="goto-article-show-page"]'),
			selectExternal: clickable('button[data-test-id="view-article-external-button"]')
		}),
		async selectArticles(articles, count) {
			articles = articles.filter((article, index) => index < count);
			for(let i = 0; i < count; i++) {
				await articles[i].checkBox();
			}
		},
		currentPageCount(articles, currentPage) {
			return articles.length - (30 * (+currentPage - 1));
		},

		draftWSInfoBanner: {
			infoBanner: isVisible('.ws-info-banner'),
			infoBannerText: text('.ws-info-banner'),
			closeBanner: clickable('.ws-info-banner .close-icon')
		},

		search: {
			articles: fillable('.search-text-box'),
			resultsVisible: isVisible('.search-results'),
			noResults: count('.search-results li span'),
			resultsCount: count('.search-results li'),
			close: clickable('.close-icon'),
			pressEscape: triggerable('keydown', '.search-text-box', { eventProperties: { keyCode: 27 } })
		},

		bulkActions: {
			exists: isVisible('.articles-bulk-actions'),
			count: count('.articles-bulk-actions-options button'),
			// buttons
			clickChangeAuthor: clickable('[data-test-id="sol-change-author-btn"]'),
			clickChangeStatus: clickable('[data-test-id="sol-change-status-btn"]'),
			clickChangeFolder: clickable('[data-test-id="sol-change-folder-btn"]'),
			clickBulkDelete: clickable('[data-test-id="sol-bulk-delete-btn"]'),
			// confirm action
			confirmChangeAuthor: clickable('[data-test-id="change-author-button"]'),
			confirmChangeStatus: clickable('[data-test-id="change-status-button"]'),
			confirmChangeFolder: clickable('[data-test-id="change-folder-button"]'),
			confirmBulkDelete: clickable('.solution-delete-confirm-modal [data-test-id="modal-submit"]'),
			// radio
			selectDraftStatus: clickable('[data-test-field-name="status"] [value="1"]'),
			selectPublishStatus: clickable('[data-test-field-name="status"] [value="2"]'),
			// modals
			modalCancel: clickable('[data-test-id="modal-cancel"]'),
			changeAuthorModal: isVisible('.solution-change-author-modal'),
			changeStatusModal: isVisible('.solution-change-status-modal'),
			changeFolderModal: isVisible('.solution-change-folder-modal'),
			deleteArticlesModal: isVisible('.solution-delete-confirm-modal'),
			// infobanner
			publishInfoBanner: isVisible('.info-banner')
		},

		articleStatusFilter: {
			scope: '[data-test-id="article-status-filter"]',
			exists: isVisible(),
			filterButtonVisible: isVisible('[data-test-id="article-status-filter-btn"]'),
			clickFilterButton: clickable('[data-test-id="article-status-filter-btn"]'),
			countBadgeExists: isVisible('[data-test-id="article-status-filter-count"]'),
			countBadgeText: text('[data-test-id="article-status-filter-count"]')
		},

		articleStatusFilterModal: {
			scope: '.article-status-filter-modal [role="dialog"]',
			statusFieldScope: '.article-status-filter-modal [data-test-field-name="status"]',
			dropdownOptions: collection('.ember-power-select-option', {
				text: text()
			}, { resetScope: true }),
			exists: isVisible(),
			clickApply: clickable('[data-test-id="article-status-filter-apply"]'),
			clickModalCancel: clickable('[data-test-id="modal-cancel"]'),
			resetButtonExists: isVisible('[data-test-id="article-status-filter-reset"]'),
			clickReset: clickable('[data-test-id="article-status-filter-reset"]'),
			openArticleStatusDropdown: clickable('[data-test-field-name="status"] .ember-power-select-trigger'),
			openReviewDateDropdown: clickable('[data-test-field-name="reviewDate"] .ember-power-select-trigger'),
			reviewDateTriggerText: text('[data-test-field-name="reviewDate"] .ember-power-select-trigger'),
			statusChipRemoveCount: count('[data-test-field-name="status"] .ember-power-select-multiple-remove-btn'),
			clickFirstStatusSelectionRemove: clickable('[data-test-field-name="status"] .ember-power-select-multiple-remove-btn')
		},

		folderMeta: {
			isCountNextToNameExist: isPresent('[data-test-id="table-name-count"]'),
			isMetaContainerExist: isPresent('.folder-meta-container'),
			name: text('[data-test-id="folder-name"]'),
			description: text('.folder-description'),
			withoutFHFeature: {
				visibilityVisible: isPresent('.folder-visibility'),
				managedByVisible: isPresent('.folder-managed-by-groups')
			},
			withFHFeature: {
				articleCountExist: isPresent('[data-test-id="meta-articles-count"]'),
				folderCountExist: isPresent('[data-test-id="meta-folders-count"]'),
				visibilityExist: isPresent('[data-test-id="meta-visibility"]'),
				managedByExist: isPresent('[data-test-id="meta-managed-by"]')
			},
			articleCount: text('[data-test-id="meta-articles-count"] span.meta-value'),
			folderCount: text('[data-test-id="meta-folders-count"] span.meta-value'),
			visibilityData: text('[data-test-id="meta-visibility"] span.meta-value'),
			managedByData: text('[data-test-id="meta-managed-by"] span.meta-value')
		}
	}
});
