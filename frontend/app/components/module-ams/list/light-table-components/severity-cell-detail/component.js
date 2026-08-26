import Component from '@glimmer/component';

import { SEVERITY_COLOR_MAP } from 'freshservice/constants/ams/details';

export default class ModuleAmsListLightTableComponentsSeverityCellDetailComponent extends Component {
	get badgeType() {
		return SEVERITY_COLOR_MAP[this.args.value];
	}
}
