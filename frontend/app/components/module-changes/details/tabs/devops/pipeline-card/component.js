import Component from '@glimmer/component';
import { PIPELINE_STATUS_MAP } from 'freshservice/constants/devops';

export default class DevopsEntityListComponent extends Component {

	object = this.args.object;
	get statusText() {
		return PIPELINE_STATUS_MAP[this.object.source]?.[this.object.status]?.text || '';
	}

	get statusClass() {
		return PIPELINE_STATUS_MAP[this.object.source]?.[this.object.status]?.badgeClass || 'hide';
	}
}
