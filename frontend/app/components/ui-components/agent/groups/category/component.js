import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AgentGroupsCategoryComponent extends Component {
	@tracked groups = this.args.groups || [];
	@tracked searchText = '';
	
	get isGroupsSearchActive() {
		return this.searchText.length > 0;
	}

	@action
	onGroupsSearch(event) {
		this.searchText = event.target.value.toLowerCase();
		this.groups = this.filterGroupBySearchText(this.args.groups, this.searchText);
	}

	filterGroupBySearchText(groups, searchText) {
		if(searchText) {
			return groups.filter(group => group.name.toLowerCase().includes(searchText));
		} else {
			return groups;
		}
	}

	@action
	onGroupsUpdate() {
		this.groups = this.filterGroupBySearchText(this.args.groups, this.searchText);
	}
}
