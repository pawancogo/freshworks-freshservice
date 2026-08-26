import {
	text, collection, triggerable
} from 'ember-cli-page-object';

import TimelineList from 'freshservice/tests/pages/components/app-components/timeline-list';
import Details from 'freshservice/tests/pages/components/app-components/status-page/updates/details';
import CancelConfirmation from 'freshservice/tests/pages/components/ui-components/ui-modal/cancel-confirmation';

export default {
	title: text('[data-test-id="status-updates-title"]'),
	titleAddBtn: {
		scope: '[data-test-id="status-updates-title-add-btn"]'
	},
	items: collection('[data-test-id="timeline-list-item"]', {
		...Details,
        hoverOnMaintenanceUpdate: triggerable('mouseenter')
	}),
	emptyMsg: TimelineList.emptyMsg,

	deleteConfirmation: {
		...CancelConfirmation
	},
};
