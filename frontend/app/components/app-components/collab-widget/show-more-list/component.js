import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ShowMoreList extends Component {
	@tracked showAll = false;

	@service intl;

	get displayList() {
		return this.showAll ? this.args.list : this.args.list.slice(0, this.args.displayCount);
	}

	get showMoreText() {
		return this.showAll
			? this.intl.t('fs.common.show_less')
			: this.intl.t('collab_widget.show_more', {
					count: this.args.list.length - this.args.displayCount,
			  });
	}

	@action
	toggleShowMoreBtn() {
		this.showAll = !this.showAll;
	}

	@action
	updateShowMore() {
		if(!this.args.isVisible) this.showAll = false;
	}
}
