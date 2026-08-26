import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';

const MAX_BAR_IN_COLUMN = 4;
const MAX_DEFAULT_VISIBLE_RECORDS = 12;
const NUM_VALUE_FOR_UNLIMITED = -1;

export default class appDataVisualisation extends Component {

	@service intl;
	@service currentAccount;

	get graphData() {
		const graphData = this.args.data.graph_data || [];
		const nestedData = graphData[0]?.data;
		return Array.isArray(nestedData?.[0]?.data) ? nestedData : graphData;
	}

	get occupyContainer() {
		return this.graphData.length > MAX_BAR_IN_COLUMN;
	}

	get showViewMoreBtn() {
		return this.graphData.length > MAX_DEFAULT_VISIBLE_RECORDS;
	}

	get formatedData() {
		const limit = this.args.displayAllRecords ? this.graphData.length : MAX_DEFAULT_VISIBLE_RECORDS;
		return this.graphData.slice(0, limit).map((elem) => {
			let totalText = this.intl.t('fs.applications.detail.visuals.usage_total_text', { 
				total: elem.metric
					? `${elem.data[0]} ${elem.metric}`
					: elem.data[0]
			});

			let unlimitedTest = this.intl.t('fs.applications.detail.visuals.usage_unlimited_text', { 
				metric: elem.metric
			});

			return {
				title: elem.name,
				badgeContent: elem.description,
				progress: elem.data[1],
				total: elem.data[0],
				totalText: elem.data[0] === NUM_VALUE_FOR_UNLIMITED
					? unlimitedTest
					: totalText,
			}
		});
	}

	get leftColData() {
		let halfIndex = Math.ceil(this.formatedData.length / 2);
		
		return this.occupyContainer
			? this.formatedData.slice(0, halfIndex)
			: this.formatedData;
	}

	get rightColData() {
		let halfIndex = Math.floor(this.formatedData.length / 2);

		return this.occupyContainer
			? this.formatedData.slice(-halfIndex)
			: null;
	}

	@action
	onViewMore() {
		this.args.onViewMore();
	}
	
	@action
	navigateToUserView(data) {
		this.args.navigateToUserView({
			filter: jsonStringify([{
				condition: 'license_type', 
				operator: 'is_in',
				value: data.title
			}]),
			page: 1, per_page: 20,
			view_name: 'all', view_override: null
		});
	}

}
