import Component from "@glimmer/component";
import { TIMELINE } from "freshservice/constants/admin/status-page/preview";
import { inject as service } from '@ember/service';

export default class AdminStatusPageServiceItemPreviewComponent extends Component {
  timelineDays = TIMELINE;

	@service intl;

	get showUptimeHistory() {
		return this.args.service.settings?.uptime_history;
	}

	get operationalLabel() {
		return this.intl.t('fs.status_page.preview.operational', {
			locale: 'en'
		});
	}
}
