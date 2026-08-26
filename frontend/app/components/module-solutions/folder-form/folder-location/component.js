import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(folders) {
		const totalPages = Math.ceil(+folders.meta.count/+folders.meta.per_page);
		const currentPage = +folders.meta.page;
		this.canLoadMore = totalPages > currentPage;
	}
});

export default class FolderLocation extends Component {
	@service store;
	@service infinity;
	@service intl;
	@service fetch;
	@service currentAccount;

	model              = this.args.model;
	categories         = this.args.categories;
	categoryId         = this.model.categoryId;
	parentId           = this.model.parentId;
	categoryBreadCrumb = [{title: this.intl.t('fs.solutions.categories'), testId: 'category'}];
	isArticle = (this.model.constructor.modelName === 'article');

	@tracked isFolder        = this.model.parentId;
	@tracked folders         = [];
	@tracked highlightedItem = this.model.categoryId;
	@tracked breadcrumbs     = [...this.categoryBreadCrumb];
	@tracked selectedItemId;

	get iconName() {
		return this.isFolder ? 'folder-blue': 'solution-category';
	}

	get showIcon() {
		return this.isFolder || !this.currentAccount.isMultiWorkspaceMode;
	}

	// To show the InfinityLoader only to the folders list not to the category list
	get showInfinityLoader() {
		return this.isFolder && this.folders.length;
	}

	get items() {
		return this.isFolder ? this.folders : this.categories;
	}

	// To change the submit button text
	get submitText() {
		return (this.isArticle && !this.isFolder) ? this.intl.t('fs.common.next'): this.confirmText;
    }

	get confirmText() {
		return this.args.confirmText || this.intl.t('fs.common.confirm');
	}

	// To show the loading icon when child folders or breancrumb folders are fetching from backend
	get isLoading() {
		return this.loadChildFolders.isRunning || this.updateBreadCrumb.isRunning;
	}

	constructor() {
		super(...arguments);
		let hasFolderId = this.isArticle ? this.model.folderId : this.model.parentId ;

		this.parentId = hasFolderId;
		hasFolderId && this.updateBreadCrumb.perform();
		this.selectedItemId = (hasFolderId && hasFolderId.toString()) || (this.model.categoryId && this.model.categoryId.toString());
	}

	createBreadcrumbObject(item, addOnClick = true) {
		const itemModelName = item.constructor?.modelName;
		const isCategory = item.categoryId || itemModelName === 'category';
		const breadcrumb = {
			title      : item.name,
			isCategory : isCategory,
			id         : item.id,
			item       : itemModelName ? item : this.store.peekRecord(isCategory ? 'category' : 'folder', item.id),
			testId     : `${itemModelName}-${item.id}`
		};
		addOnClick && (breadcrumb.onClick = this.onBreadCrumbClick);
		return breadcrumb;
	}

	@(task(function*() {
		const modelFolderId = this.isArticle ? this.model.folderId: this.model.parentId;
		const parentPath = yield this.fetch.request(`solutions/folders/${modelFolderId}/parent-path`);
		this.store.pushPayload(parentPath);

		const parentID = this.store.peekRecord('folder', modelFolderId).get('parent')?.get('id');
		const params = {};

		if(parentID) {
			params.parent_id = parentID;
		}
		else if(this.model.categoryId) {
			params.category_id = this.model.categoryId;
		}

		this.params = params;
		this.isFolder = Boolean(Object.keys(this.params).length);
		this.isFolder && this.loadChildFolders.perform();

		let breadcrumbs = parentPath?.folders?.map(folder => this.createBreadcrumbObject(folder));

		const selectedCategory = this.store.peekRecord('category', this.model.categoryId);
		this.isFolder && breadcrumbs.unshift(this.createBreadcrumbObject(selectedCategory));

		// Removing the last element from the breadcrumb as it is the current folder
		parentPath.folders?.length && breadcrumbs.pop();

		// Removing onClick for the last element as the last one in the breadcrumb should be just the title
		// The onClick will be added for this once the breadcrumb is updated with one more level
		const firstBreadCrumb = { title: this.categoryBreadCrumb[0].title, onClick: this.onBreadCrumbClick, testId: `category-${this.categoryBreadCrumb[0].id}` };
		breadcrumbs = [firstBreadCrumb, ...breadcrumbs];
		breadcrumbs[breadcrumbs.length - 1].onClick = null;
		this.breadcrumbs = [...breadcrumbs];
	})) updateBreadCrumb;

	addBreadCrumb(item) {
		const breadcrumbs         = [...this.breadcrumbs];
		const lastBreadcrumbIndex = breadcrumbs.length - 1;

		// Update the onClick for the previous breadcrumb item
		breadcrumbs[lastBreadcrumbIndex] = {
			...(breadcrumbs[lastBreadcrumbIndex]),
			onClick: this.onBreadCrumbClick
		};

		// Add the new breadcrumb item
		breadcrumbs.push(this.createBreadcrumbObject(item, false));
		this.breadcrumbs = breadcrumbs;
	}

	@(task(function * () {
		this.folders = yield this.infinity.model('folder', this.params, ExtendedInfinityModel);
	})) loadChildFolders;


	@action
	loadMoreFolders(folders) {
		if(folders.canLoadMore) this.infinity.infinityLoad(folders);
	}

	@action
	loadNextItems(item, loadingFromBreadCrumb = false) {
		const isCategory = item.constructor.modelName === 'category';
		const params = isCategory
			? { category_id: item.id }
			: { category_id: item.categoryId, parent_id: item.id };

		this.parentId   = !isCategory && item.id;
		this.categoryId = item.categoryId || item.id;
		this.highlightedItem = true;
		this.params = params;

		// Only categories and parent folders can load the next level folders
		if(!this.isFolder || item.hasSubfolders || (loadingFromBreadCrumb && isCategory)) {
			this.isFolder = true;
			this.addBreadCrumb(item);
			this.loadChildFolders.perform();

		}
	}

	@action
	highlightItem(item) {
		const isFolder = item.categoryId;
		this.highlightedItem = true;
		isFolder ? (this.parentId = item.id): (this.categoryId = item.id);
		this.selectedItemId = item.id;
	}

	@action
	onSubmit() {
		const selectedItem = this.items.find(item => item.id === this.selectedItemId);
		const isCategory = selectedItem?.constructor.modelName === 'category';
		/**
		 * If the submit action is on the article form and the selected item is a category,
		 * it should navigate to the folder selection page
		 */

		if(this.isArticle && isCategory) {
			this.loadNextItems(selectedItem, false);
			return;
		}
		if(this.isArticle) {
			this.model.folderId   = !this.parentId ? null : this.parentId;
		} else {
			this.model.parentId   = !this.parentId ? null : this.parentId;
		}
		this.model.categoryId = this.categoryId;

		const folderValue  = this.breadcrumbs.splice(1);
		selectedItem && folderValue.push({ title: selectedItem.name });

		//Need to update the parentId only when choosing the folders
		if(folderValue.length === 1 && !this.isArticle) {
			this.model.parentId = null;
		}
		this.args.showHideHierarchyForm(false, folderValue);
	}

	@action
	onBreadCrumbClick(breadcrumb) {
		let breadcrumbs = [...this.breadcrumbs];
		const breadcrumbIndex = breadcrumbs.findIndex(bcItem => bcItem.isCategory === breadcrumb.isCategory && bcItem.id === breadcrumb.id);

		this.selectedItemId = breadcrumbs[breadcrumbIndex+1].id;
		breadcrumbs.splice(breadcrumbIndex);

		// Positive breadcrumbIndex will always points to the folder list.
		if(breadcrumbIndex) {
			this.parentId = breadcrumb.item?.id;
			this.breadcrumbs = breadcrumbs;
			this.loadNextItems(breadcrumb.item, true);
		}
		else {
			// BreadCrumb index as 0 means it is the category list
			this.breadcrumbs = [...this.categoryBreadCrumb];
			this.isFolder = false;
		}
	}

	@action
	goBack() {
		const hasBreadcrumbLink = this.breadcrumbs.length > 1;
		const targetBreadCrumbIndex = this.breadcrumbs.length - 2;
		hasBreadcrumbLink ? this.onBreadCrumbClick(this.breadcrumbs[targetBreadCrumbIndex]) : this.args.showHideHierarchyForm(false);
	}
}
