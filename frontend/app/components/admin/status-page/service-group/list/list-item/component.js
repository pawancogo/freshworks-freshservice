import Component from '@glimmer/component';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';

export default class AdminStatusPageServiceGroupListItemComponent extends Component {

	componentPath = {
								[COMPONENT_TYPES.SERVICE]: 'admin/status-page/service-group/list/service-item',
								[COMPONENT_TYPES.GROUP]: 'admin/status-page/service-group/list/group-item'
							}

	get level() {
		return (this.args.level || 0) + 1;
	}
}
