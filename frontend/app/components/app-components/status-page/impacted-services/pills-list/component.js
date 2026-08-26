import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AppComponentsStatusPageImpactedServicesPillComponent extends Component {
	@reads('args.impactedServices') impactedServices;

	@service store;
	@service intl;

	@tracked groupedServices;
	@tracked limitedGroupedServices;
	@tracked showLimited = true;

	constructor() {
		super(...arguments);
		this.setGroupedServicesProperties();
	}

	get showViewMoreToggle() {
		return Object.keys(this.groupedServices).length > 1;
	}

	/**
	 * Groups impacted services by their `fullParentName`.
	 *
	 * Unlike Ember's `set` (which treats dots in keys as deep paths),
	 * this method uses safe literal key assignment so that values like
	 * "something.com" or "sub.group/name" are preserved as a single key.
	 *
	 * Example Input:
	 * [
	 *   { id: 1, name: "Service A", fullParentName: "Group1" },
	 *   { id: 2, name: "Service B", fullParentName: "Group1" },
	 *   { id: 3, name: "Service C", fullParentName: "something.com" }
	 * ]
	 *
	 * Example Output:
	 * {
	 *   "Group1": [
	 *     { id: 1, name: "Service A", fullParentName: "Group1" },
	 *     { id: 2, name: "Service B", fullParentName: "Group1" }
	 *   ],
	 *   "something.com": [
	 *     { id: 3, name: "Service C", fullParentName: "something.com" }
	 *   ]
	 * }
	 */
	setGroupedServices() {
		if (!this.impactedServices?.length) {
			this.groupedServices = {};
			return;
		}
		const newGroupedServices = {};

		this.impactedServices.forEach((service) => {
			const key = service.fullParentName;

			if (!newGroupedServices[key]) {
				newGroupedServices[key] = [];
			}

			newGroupedServices[key].push(service);
		});
		this.groupedServices = newGroupedServices;
	}

	/**
	 * Creating object for first group of services.
	 */
	setLimitedGroupedServices() {
		if (Object.keys(this.groupedServices).length === 0) {
			this.limitedGroupedServices = {};
			return;
		}
		let firstGroupName = Object.keys(this.groupedServices)[0];
		this.limitedGroupedServices = {
			[firstGroupName]: this.groupedServices[firstGroupName],
		};
	}

	get viewText() {
		return this.showLimited ? 'fs.common.view_more' : 'fs.common.view_less';
	}

	@action
	toggleShowLimited() {
		this.showLimited = !this.showLimited;
	}

	@action
	setGroupedServicesProperties() {
		this.groupedServices = {};
		this.limitedGroupedServices = {};
		this.setGroupedServices();
		this.setLimitedGroupedServices();
	}
}
