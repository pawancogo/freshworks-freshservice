import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { NAME_FEATURE_MAP } from 'freshservice/constants/admin/freddy-configs';

export default class AdminFreddyConfigsConfigsPanelComponent extends Component {
	@service currentAccount;
	@service intl;

	get hasSubConfigs(){
		return !!this.args.subConfigs?.length;
	}

	get panelClass(){
		let panelClassName = "config-panel-container";

		return !this.hasSubConfigs ? `${panelClassName} no-border` : panelClassName;
	}

	get isVirtualAgent(){
		return this.args.configName === "virtual_agent";
	}

	get hasState(){
		return !this.isVirtualAgent && NAME_FEATURE_MAP[this.args.configName]?.accountAttrName;
	}

}
