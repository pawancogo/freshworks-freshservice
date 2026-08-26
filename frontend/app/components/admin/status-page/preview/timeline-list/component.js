import Component from '@glimmer/component';
import { CUSTOM_STATUS_CONTENT } from 'freshservice/constants/admin/status-page/preview';

export default class AppComponentsStatusPageTimelineListComponent extends Component {
	customStatusContent = CUSTOM_STATUS_CONTENT;

	get latestItem() {
		const textColor = this.args.listItem?.[0]?.color;
		return {
			style: `color: ${textColor};`,
			color: textColor,
		};
	}

	get hasNamedStatus() {
		return this.args.listItem?.some((updateStatus) => updateStatus.name);
	}
}
