import Component from '@ember/component';
import { setProperties } from '@ember/object';

export default Component.extend({
	requestedEdits: '',
	actions: {
		showRequestEdits(approver) {
			setProperties(this, {
				requestedEdits: approver.latestRemark,
				showEditsRequiredModal: true
			});
		}
	}
});
