import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { getContrastingBackgroundWithOpacity } from 'freshservice/utils/modules/status-page/update';

export default class AppComponentsStatusPageUpdatesStatusComponent extends Component {
	@service intl;

	constructor() {
		super(...arguments);
	}

	// If resolutionNote is true and modelStatusName is not present, return 'Resolved'
	// Otherwise, return modelStatusName or 'Update'
	get statusName() {
		const modelStatusName = this.args.model?.status?.get('name');

		if (this.args.model?.resolutionNote && !modelStatusName) {
			return this.args.isMaintenanceUpdate
				? this.intl.t('fs.status_page.schedule_maintenance.status.completed')
				: this.intl.t('fs.common.resolved');
		}

		return modelStatusName || this.intl.t('fs.common.update');
	}

	get statusStyle() {
		const textColor = this.args.model.status.get('color') || '#27313b';
		const borderColor = getContrastingBackgroundWithOpacity(textColor, 0.4);
		const backGroundColor = getContrastingBackgroundWithOpacity(textColor, 0.1);
		return `color: ${textColor};
            border: 1px solid ${borderColor};
            background: ${backGroundColor};`;
	}
}
