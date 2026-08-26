import Component from "@glimmer/component";
import { inject as service } from "@ember/service";

export default class ModuleTasksListBulkActionsFailedItemsComponent extends Component {
	@service intl;

	selectedItems = this.args.bulkSelectedItems;
	errors = {};

	constructor() {
		super(...arguments);
		this.constructFailedItems();
	}

	/**
	 * Construct the failed items object
	 */
	constructFailedItems() {
		this.args.bulkFailedItems.forEach(item => {
			let errorHeading = this.intl.t(`fs.tasks.bulk_actions.error_codes.${item.code}`),
				taskIds = this.selectedItems.filter(task => item.ids.includes(Number(task.id)));

			this.errors[errorHeading] = taskIds;
		})
	}
}