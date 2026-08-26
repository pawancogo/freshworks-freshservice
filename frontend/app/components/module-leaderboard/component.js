import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

import {
	FIELD_MONTH, CATEGORY_KEYS,
	AGENTS_URL, GROUPS_URL,
	PER_PAGE
} from 'freshservice/constants/leaderboard';
export default class LeaderboardComponent extends Component {
	@service currentAccount;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service router;
	@service workspaces;

	monthChoices = this.getMonthChoices();
	categoryKeys = [...CATEGORY_KEYS];

	@tracked selectedGroup = this.args.tab === "agents" ? this.getSelectedGroup() : null;
	@tracked selectedMonth = this.getSelectedMonth();
	@tracked data = [];
	@tracked loading = true;

	constructor() {
		super(...arguments);
		if (!this.currentAccount.hasFeature('surveys')) {
			this.categoryKeys.splice(1, 1);
		}
		this.loadModelData.perform();
	}

	get groupAgentsURL() {
		return `${ GROUPS_URL }/${ this.selectedGroup.name }/agents`;
	}

	get currentWorkspaceName() {
		return this.workspaces.getWorkspacePropertyById(this.args.workspace_id, 'name');
	}

	@(task(function*() {
		const otherParams = `&date_range=${ this.selectedMonth.name }&page=1&per_page=${ PER_PAGE }`;
		let url;
		switch (this.args.tab) {
			case "agents":
				url = this.selectedGroup && this.selectedGroup.name != -1 ? this.groupAgentsURL : AGENTS_URL;
				break;
			case "groups":
				url = GROUPS_URL;
				break;
		}
		const wsParam = this.args.workspace_id ? `&workspace_id=${this.args.workspace_id}` : '';
		this.loading = true;
		let responses = yield Promise.all(
			this.categoryKeys.map((category) => {
				if (!category) {
					return true;
				}
				return this.fetch.request(`${ url }?category=${category}${wsParam}${otherParams}`)
			})
		).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
		this.data = this.constructTableData(responses);
		this.loading = false;
	}).restartable()) loadModelData;

	getTableTotalRows(responsesArr) {
		let totalRows = 0;
		const categoriesCount = this.categoryKeys.length;
		const tab = this.args.tab;
		for (let categoryIndex = 0; categoryIndex < categoriesCount; ++categoryIndex) {
			if (totalRows < responsesArr[categoryIndex][tab].length) {
				totalRows = responsesArr[categoryIndex][tab].length;
			}
		}
		return totalRows;
	}

	setFullName(userData) {
		userData.name = userData.last_name ? `${ userData.first_name } ${ userData.last_name }` : userData.first_name;
	}

	constructTableData(responses) {
		let data = [];
		const tab = this.args.tab;
		const categoriesCount = this.categoryKeys.length;
		const totalRows = this.getTableTotalRows(responses);
		for (let categoryIndex = 0; categoryIndex < categoriesCount; ++categoryIndex) {
			const category = responses[categoryIndex][tab];
			for(let dataIndex = 0; dataIndex < totalRows; ++dataIndex) {
				if (!data[dataIndex]) {
					data[dataIndex] = [];
				}
				let categoryEntry = category[dataIndex];
				if (categoryEntry) {
					if (tab == "agents") {
						this.setFullName(categoryEntry);
					}
					data[dataIndex].push(categoryEntry);
				}
				else {
					data[dataIndex].push({});
				}
			}
		}
		return data;
	}

	@action
	onChangeSelectGroup(group) {
		this.selectedGroup = group;
		this.args.updateQueryParam({
			queryParams: {
				group_id: group.name != -1 ? group.name : null
			}
		});
	}

	@action
	onUpdateParams() {
		this.loadModelData.perform();
	}

	@action
	didInsert(element) {
		element.focus();
	}

	@action
	onChangeSelectMonth(month) {
		this.selectedMonth = month;
		this.args.updateQueryParam({
			queryParams: {
				date_range: month.name
			}
		});
	}

	getMonthChoices() {
		const intl = this.intl;
		return FIELD_MONTH.map(function(field) {
			return {
				name: field.value,
				value: intl.t(field.key)
			}
		});
	}

	getSelectedMonth() {
		// This is done to get queryParam value from common parent controller for both agents and groups.
		const { date_range } = this.router.currentRoute.queryParams;
		if (!date_range) {
			return this.monthChoices[0];
		}
		return this.monthChoices.find(function (month) {
			return month.name === date_range;
		});
	}

	getSelectedGroup() {
		const group_id = this.args.group_id;
		const groups = this.args.groups;
		if (!group_id) {
			return groups[0];
		}
		return groups.find(function (group) {
			return group.name == group_id;
		});
	}
}
