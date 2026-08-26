import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { DISRUPTION_CONFIG } from 'freshservice/constants/common/collaborations/status-page/disruption';
import { action } from '@ember/object';
/**
 * StatusPageListModal - A side modal panel for selecting status pages
 * @param {boolean} isOpen - Controls whether the modal is visible
 * @param {string} disruptionType - Type of disruption: 'incident' | 'maintenance'
 *                                  Used for i18n labels and descriptions
 * @param {Array} statusPages - List of status page objects to display
 * @param {Function} onClose - Callback when modal is closed (via outside click, escape, or close button)
 * @param {Function} onStatusPageSelect - Callback when a status page is selected (receives statusPage object)
 */
export default class StatusPageListModalComponent extends Component {
	@service intl;

	/**
	 * Returns the appropriate title translation key based on disruption type
	 * @returns {string} Translation key for the modal title
	 */
	get titleKey() {
		return DISRUPTION_CONFIG[this.args.disruptionType]?.title;
	}

	@action
	onStatusPageSelectKeyDown(statusPage, event) {
		if (event.key === 'Enter') {
			this.args.onStatusPageSelect(statusPage);
		}
	}
}

