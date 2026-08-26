import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

import {
	JIRA,
	PIVOTAL_TRACKER,
	FRESHDESK,
	PAGERDUTY,
	LOGMEIN
} from 'freshservice/constants/widgets-sidebar/common';

export default class AppComponentsNativeIntegrationsComponent extends Component {
	@service nativeIntegration;

	get jiraAppInstalled() {
		return this.nativeIntegration.isAppInstalled(JIRA);
	}

	get pivotalTrackerAppInstalled() {
		return this.nativeIntegration.isAppInstalled(PIVOTAL_TRACKER);
	}

	get freshdeskAppInstalled() {
		return this.nativeIntegration.isAppInstalled(FRESHDESK);
	}

	get pagerDutyAppInstalled() {
		return this.nativeIntegration.isAppInstalled(PAGERDUTY);
	}

	get logmeinAppInstalled() {
		return this.nativeIntegration.isAppInstalled(LOGMEIN);
	}
}
