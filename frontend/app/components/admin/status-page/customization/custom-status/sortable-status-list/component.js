import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
export default class AdminStatusPageCustomizationCustomStatusSortableStatusListComponent extends Component {
	@service store;
	@service intl;
	@service('status-page') statusPageService;
	@reads('args.schema') schema;

	get statuses() {
		return this.statusPageService.statusGroups[this.schema.name];
	}

	get limits() {
		return this.statusPageService[this.schema.fieldOptions.limitProperty];
	}

	get disruptionType() {
		return this.schema?.fieldOptions?.disruptionType;
	}

	get groupName() {
		return this.disruptionType;
	}

	get addButtonState() {
		let tooltipMessage = '';

		if (this.statuses?.length >= this.limits.max_live_statuses) {
			tooltipMessage = this.intl.t(
				'fs.status_page.customization.custom_status.tooltip_info.max_limit_reached',
				{
					max_count: this.limits.max_live_statuses,
				}
			);
		}
		if (this.limits.used_quota >= this.limits.total_quota) {
			tooltipMessage = this.intl.t(
				'fs.status_page.customization.custom_status.tooltip_info.cannot_create'
			);
		}

		return {
			disableAddButton: Boolean(tooltipMessage),
			tooltipMessage,
		};
	}

	updateStatusesPosition(statuses) {
		statuses.forEach((item, index) => {
			item.position = index + 1;
		});
	}

	@action
	onReorder(newOrderedStatuses) {
		this.updateStatusesPosition(newOrderedStatuses);
		this.statusPageService.setStatusGroups({
			[this.schema.name]: A(newOrderedStatuses),
		});
	}

	@action
	onDeleteItem(item) {
		const filteredStatuses = this.statuses.filter(
			(status) => status.position !== item.position
		);
		this.updateStatusesPosition(filteredStatuses);
		this.statusPageService.setStatusGroups ({
			[this.schema.name]: A(filteredStatuses)
		});
	}

	@action
	onAddItem() {
		// Create a new record using Ember Data, Model will add default color and name.
		const newStatus = this.store.createRecord('statusPage/disruptionStatus', {
			type: this.disruptionType,
			position: this.statuses.length + 1,
		});
		this.statusPageService.setStatusGroups({
			[this.schema.name]: A([...this.statuses, newStatus])
		});
	}
}
