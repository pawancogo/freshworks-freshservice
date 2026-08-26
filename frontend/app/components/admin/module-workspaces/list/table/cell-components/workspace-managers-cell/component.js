import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ModuleTicketsListEmberTableComponentsStateCellComponentComponent extends Component {
	@service intl;
	@service currentUser;
	@tracked infoTop = 0;
	@tracked infoLeft = 0;
	@tracked showManagerInfo = false;

	wsManagerPopupWidth = 225;

	get managersList() {
		return this.args.row.managers ? this.args.row.managers : []
	}

	get managerCount() {
		return this.managersList ? this.managersList.length : 0;
	}

	get moreCount() {
		return this.managerCount > 1 ? this.managerCount - 1 : 0;
	}

	get managers() {
		return this.managersList.map(manager => {
			return {
				name: `${manager.first_name} ${manager.last_name || ''}`,
				id: manager.agent_id
			};
		});
	}

	get firstManagerData () {
		const firstManager = this.managersList[0] || {};
		return {
			name: `${firstManager.first_name} ${firstManager.last_name || ''}`,
			id: firstManager.agent_id
		};
	}

	get shouldShowManager() {
		return this.currentUser.hasAbility('view_agents', this.args.row.id);
	}

	@action
	onWsManagerCountHover(event) {
		const target = event.target;
		const rect = target.getBoundingClientRect();
		const tooltipWidth = 225; // width of the tooltip
		const offset = 8; // vertical spacing between +13 more and tooltip
	
		this.infoTop = rect.top + window.scrollY - offset - 100;
		this.infoLeft = rect.left + window.scrollX + rect.width / 2 - tooltipWidth / 2;
		this.showManagerInfo = true;
	}

	@action
	onWsManagerCountMouseLeave() {
		setTimeout(() => { this.showManagerInfo = false; }, 200);
	}
}