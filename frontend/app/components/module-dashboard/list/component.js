import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { MIN_LIST_FOR_SEARCH } from 'freshservice/constants/dashboard/list';

export default class DashboardList extends Component {

	@tracked searchResultsView = false;
	@tracked dashboardListItems = this.args.teamDashboard;

	get dashboardList() {
		return this.args.dashboardList;
	}

	get searchEnabled() {
		return this.args.dashboardList.length >= MIN_LIST_FOR_SEARCH;
	}

	@action
	searchList(ev) {
		let term = ev.target.value.toLowerCase().trim();
		this.searchResultsView = term.length > 0;

		if(this.searchResultsView) {
			this.dashboardListItems = this.dashboardList.filter(dashboard => dashboard.name.toLowerCase().indexOf(term)>=0)
		}
		else {
			this.dashboardListItems = this.args.teamDashboard;
		}
	}

	@action
	clearSearch() {
		if(this.searchEnabled) {
			document.getElementById('dashboard-list-search').value = '';
			this.searchResultsView = false;
		}
		this.dashboardListItems = this.args.teamDashboard;
	}

	/*
		To disable navigating through the menu items in the list
		via arrow left and arrow right keys
	*/
	@action
	disableMenuNavigation(ev) {
		if(ev.key === "ArrowRight" || ev.key ===  "ArrowLeft") {
			ev.stopImmediatePropagation();
		}
	}
}
