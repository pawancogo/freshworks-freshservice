import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

//constants
import {
	ARTICLE_REORDER_URL,
	FOLDER_REORDER_URL,
	REORDER_PERPAGE,
	REORDER_STARTINGPAGE
} from 'freshservice/constants/solutions/article';

import dragDropLib from 'freshservice/utils/drag-sort-lib';

export default class ArticleFolderReorder extends Component {
	reorderPosition = null;
	isArticleModal = this.args.isArticleModal;

	@service flashMessages;
	@service fetch;
	@service infinity;
	@service solutions;
	@service intl;

	constructor() {
		super(...arguments);
		this.reorderPosition = {
			"reorderlist": {}
		};
		if(this.isArticleModal) {
			this.reorderPosition.folder_id = this.args.folderModel.id;
		} else {
			this.reorderPosition.category_id = this.args.folderModel.categoryId;
		}
		this.loadModel.perform();
	}

	get modalTitle() {
		return  this.intl.t(this.isArticleModal ? 'fs.solutions.article.reorder' : 'fs.solutions.folder.reorder');
	}

	@(task(function*() {
		let params = {
			perPage: REORDER_PERPAGE,
			startingPage: REORDER_STARTINGPAGE
		};
		if(this.solutions.hasMultiLingual && !this.solutions.isDefaultLanguage) {
			params['language'] = this.solutions.currentLang;
		}
		if(this.isArticleModal) {
			params.folder_id = this.args.folderModel.id;
		} else {
			params.category_id = this.args.folderModel.categoryId;
			params.parent_id = this.args.folderModel.id;
		}
		this.model = yield this.infinity.model(this.args.reorderModelName, params);
	}).drop()) loadModel;

	@(task(function*() {
		if (Object.keys(this.reorderPosition.reorderlist).length) {
			let body = this.reorderPosition;
			let url = this.isArticleModal ? ARTICLE_REORDER_URL : FOLDER_REORDER_URL;

			yield this.fetch.request(url, {
				method: this.isArticleModal ? 'PATCH' : 'PUT',
				body
			}).then(() => {
				this.flashMessages.success(this.intl.t('fs.solutions.actions.updated.' + (this.isArticleModal ?'reorder': 'folder_reorder')));
				this.args.updateModal("reorderModal", false);
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		}
	}).drop()) updateReorder;

	@action
	saveReorder() {
		this.updateReorder.perform();
	}

	@action
	loadMoreRecords(records) {
		if (records !== undefined) {
			records._totalPages = Math.ceil(records.meta.count / records.meta.per_page);
			this.infinity.infinityLoad(records);
		}
	}

	@action
	dragStartAction({ event, element }) {
		if (event && element) {
			dragDropLib.updateElementPosition(event, element, '.ember-alert');
		}
	}

	@action
	dragEndAction({ sourceList, sourceIndex, targetList, targetIndex }) {
		dragDropLib.updateReorderPositions({ sourceList, sourceIndex, targetList, targetIndex, reorderPosition: this.reorderPosition }, {});
	}
}
