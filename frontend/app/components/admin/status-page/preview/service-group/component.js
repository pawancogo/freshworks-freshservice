import Component from "@glimmer/component";
import { inject as service } from '@ember/service';

export default class AdminStatusPageServiceGroupPreviewComponent extends Component {
	@service intl;

	get showUptimeHistory() {
		return this.args.group.settings?.uptime_history;
	}

	get expandOnLoad() {
		return this.args.group.settings?.expand_on_load;
	}

	get operationalLabel() {
		return this.intl.t('fs.status_page.preview.operational', {
			locale: 'en'
		});
	}
}
