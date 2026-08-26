import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

import { calculateDropdownField } from 'freshservice/utils/common';

/**
 * This component is used to display assets field in table
 */
export default class ModuleAmsListTableTagCellComponent extends Component {

	@service currentUser;

	@reads('currentUser.isRtl') isRtl;
	@reads('args.row.tags') tags;
	@reads('tags.firstObject') firstTag;

	get hasMoreTags() {
		return this.tagsCount > 1;
	}

	get tagsCount() {
		return this.tags?.length;
	}

	get moreTagsCount() {
    return this.tagsCount - 1;
  }
	@action
	calculatePosition(trigger, content) {
		return calculateDropdownField(trigger, content, this.isRtl, 20);
	}
}
