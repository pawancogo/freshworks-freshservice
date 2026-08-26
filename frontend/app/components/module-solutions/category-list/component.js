import classic from 'ember-classic-decorator';
import { tagName } from '@ember-decorators/component';
import { inject as service } from '@ember/service';
import { alias } from '@ember/object/computed';
import Component from '@ember/component';
import { set, action, computed } from '@ember/object';
//constants
import { CATEGORY_REORDER_URL } from 'freshservice/constants/solutions/article';
import { run } from '@ember/runloop';

import dragDropLib from 'freshservice/utils/drag-sort-lib';

@classic
@tagName('')
export default class CategoryList extends Component {
	@service fetch;
	@service store;
	@service solutions;
	@service currentUser;

	reorderPosition = null;
	canDragSortCategories = true;

	@alias('solutions.selectedCategoryId') selectedCategoryId;

	@computed
	get categoryList() {
		return this.store.peekAll('category');
	}

	@computed('categoryList.{length,@each.position}')
	get sortedCategoryList() {
		return this.categoryList
			.filter(category => category.id)
			.sort((a, b) => (a.position > b.position) ? 1 : -1);
	}

	get isDraggingEnabled() {
		return this.canDragSortCategories && this.currentUser.hasAbilities(['manage_solutions']);
	}

	@action
	dragEndAction({ sourceList, sourceIndex, targetList, targetIndex }) {

		set(this, 'reorderPosition', {
			'reorderlist': {}
		});

		dragDropLib.updateReorderPositions(
			{ sourceList, sourceIndex, targetList, targetIndex, reorderPosition: this.reorderPosition },
			{ url: CATEGORY_REORDER_URL, fetch: this.fetch, updatePositionsInList: true }
		);

		let folderContent = document.querySelectorAll('.folder-panel-content');

		for (var index = 0; index < folderContent.length; index++) {
			folderContent[index].style.display = "contents";
		}
	}

	@action
	dragStartAction({ event, element }) {

		run.next(() => {
			let folderContent = document.querySelectorAll('.folder-panel-content');

			for (var index = 0; index < folderContent.length; index++) {
				folderContent[index].style.display = "none";
			}
		});

		if (event && element) {
			dragDropLib.updateElementPosition(event, element, '.category-header');
		}
	}
}
