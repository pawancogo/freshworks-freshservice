import Component from '@glimmer/component';

import { inject as service } from '@ember/service';

export default class ServiceCategoryList extends Component {
	@service intl;

	get categories() {
		if(this.args.categories?.length === 0) {
			return [];
		}
		let categories = this.args.categories.toArray();
		categories.unshift({
			id: null,
			name: this.intl.t('fs.request_items.catalog_list.all_items')
		});

		return categories;
	}

	get showFullPageEmptyState () {
		return this.args.showFullPageEmptyState;
	}
}
