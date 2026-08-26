import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { interpolation } from 'freshservice/utils/string';
import translatePaths from 'freshservice/utils/translate-path-value';
import { jsonStringify } from 'freshservice/utils/common';

// Constants
import {
	DETAILS_MODAL_PROPERTIES
} from 'freshservice/constants/relationship-map';
import { SERVICE_TYPE_REF_MAX, SERVICE_TYPE_REF_MIN } from 'freshservice/constants/services/common';

export default class UnresolvedIssues extends Component {

	timeLimitQueryOneMonth = { 'value': 'in_the_last_one_month', 'condition': 'updated_at', 'operator': 'in_the_last' };
	unresolved = { value: ["0"], condition: "status", operator: "is_in", type: "default" };

	@service intl;
	@service fetch;
	@service router;
	@service flashMessages;
	@service currentAccount;

	@tracked issueCount = {};

	constructor() {
		super(...arguments);
		translatePaths(DETAILS_MODAL_PROPERTIES.TABS, this.intl);
		this.fetchIssueCount();
	}

	fetchIssueCount() {
		if (this.router.currentRoute?.name === 'services.relationship-map') {
			const ticketCountUrl = interpolation(DETAILS_MODAL_PROPERTIES.SERVICE_TICKETS_COUNT_URL, { id: this.args.nodeDetails.display_id, queryHash: encodeURIComponent(jsonStringify([this.timeLimitQueryOneMonth, this.unresolved]))});
			const changeCountUrl = interpolation(DETAILS_MODAL_PROPERTIES.SERVICE_CHANGES_COUNT_URL, { id: this.args.nodeDetails.display_id, queryHash: encodeURIComponent(jsonStringify([this.timeLimitQueryOneMonth])) });
			Promise.all([
				this.fetch.request(ticketCountUrl),
				this.fetch.request(changeCountUrl)
			]).then((response) => {
				this.issueCount = {
					changes_count: response[1].count,
					problems_count: 0,
					releases_count: 0,
					tickets_count: response[0].count
				}
			});
		} else {
			let url = interpolation(DETAILS_MODAL_PROPERTIES.ISSUE_COUNT_URL, {id: this.args.nodeDetails.display_id});

			this.fetch.request(url)
				.then(data => this.issueCount = data.issues);
		}
	}

	get issueTabs() {
		let issueCount = this.issueCount;
		return DETAILS_MODAL_PROPERTIES.TABS.map(tab => {
			let count = issueCount[tab.countKey];
			return {
				...tab,
				count: count,
				formatedCount: count && count.toString().length === 1
					? `0${count}`
					: count
			};
		});
	}

	get hasIssues() {
		let counts = Object.values(this.issueCount);

		return counts.length
			? counts.reduce((accumulator, currentValue) => accumulator + currentValue)
			: true;
	}

	get assetAssociationsURL() {
		const assetRefId = this.args.currentNodeData?.asset_type_ref_id;
	 	const isService = assetRefId && (assetRefId >= SERVICE_TYPE_REF_MIN && assetRefId <= SERVICE_TYPE_REF_MAX);
		return (this.router.currentRoute?.name === 'services.relationship-map' && isService) ? `a/services/${this.args.nodeDetails.display_id}#associations` : `cmdb/items/${this.args.nodeDetails.display_id}#requests`;
	}

}
