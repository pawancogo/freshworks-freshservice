import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AdminItomOCSEscalationPoliciesShowNotifierBeforeOptionComponent extends Component {

	@tracked activeTab = 0;

	get navItems() {
		return this.args.navItems.filter((navItem) => {
			return this.args.select.results.some(item => item.groupName === navItem.groupName);
		});
	}

	@action
	setTabIndex() {
		this.onChangeTab(this.activeTab);
	}

	@action
	onChangeTab(tab) {
		this.activeTab = tab;
		const select = this.args.select;
		const newTabFirstOption = select.results[tab]?.options[0];
		select.actions.highlight(newTabFirstOption);
		this.args.onChangeTab?.(tab, this.args.select);
	}

}
