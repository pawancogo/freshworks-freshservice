import classic from 'ember-classic-decorator';
import { tagName } from '@ember-decorators/component';
import Component from '@ember/component';
import { set, action, computed } from '@ember/object';
import { inject as service } from '@ember/service';

//constants
import { FOLDER_REORDER_URL } from 'freshservice/constants/solutions/article';

import dragDropLib from 'freshservice/utils/drag-sort-lib';

@classic
@tagName('')
export default class FolderList extends Component {
	@service solutions;
	@service fetch;
	@service currentUser;

	reorderPosition = null;
	canDragSortFolders = true;

	@computed('category.folders.{length,@each.position}')
	get sortedFoldersList() {
		return this.category.folders
			.filter(folder => folder.id && !folder.parentId)
			.sort((a, b) => (a.position > b.position) ? 1 : -1);
	}

	@computed('category.id')
	get categoryId() {
		return this.category.id;
	}

	get isDraggingEnabled() {
		return this.canDragSortFolders && this.currentUser.hasAbilities(['manage_solutions']) && this.sortedFoldersList?.length > 1;
	}

	@action
	dragEndAction({ sourceList, sourceIndex, targetList, targetIndex }) {
		set(this, 'reorderPosition', {
			"category_id": this.category.id,
			"reorderlist": {}
		});

		dragDropLib.updateReorderPositions(
			{ sourceList, sourceIndex, targetList, targetIndex, reorderPosition: this.reorderPosition },
			{ url: FOLDER_REORDER_URL, fetch: this.fetch, updatePositionsInList: true }
		);
	}

	@action
	dragStartAction({ event, element }) {
		if (event && element) {
			dragDropLib.updateElementPosition(event, element, '.folder-header');
		}
	}
}
