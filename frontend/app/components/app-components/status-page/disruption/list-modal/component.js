import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { DISRUPTION_CONFIG } from 'freshservice/constants/common/collaborations/status-page/disruption';
/**
 * DisruptionListModal - A side modal panel for displaying published disruptions
 * @param {boolean} isOpen - Controls whether the modal is visible
 * @param {string} disruptionType - Type of disruption: 'incident' | 'maintenance'
 *                                  Used for i18n labels and descriptions
 * @param {Array} disruptions - List of disruption objects to display
 * @param {Object} config - Widget configuration passed to the disruption list
 * @param {Function} onClose - Callback when modal is closed (via outside click, escape, or close button)
 * @param {Function} onDisruptionSelect - Callback when a disruption item is clicked
 * @param {Function} onPublishClick - Callback when the "Publish" button in header is clicked
 */
export default class DisruptionListModalComponent extends Component {
	@service intl;

	/**
	 * Returns the appropriate title translation key based on disruption type
	 * @returns {string} Translation key for the modal title
	 */
	get titleKey() {
		return DISRUPTION_CONFIG[this.args.disruptionType]?.title;
	}

	/**
	 * Returns the appropriate description translation key based on disruption type
	 * @returns {string} Translation key for the description
	 */
	get descriptionKey() {
		const config = DISRUPTION_CONFIG[this.args.disruptionType];
		return this.args.disruptionListMode === 'details'
			? config?.description
			: config?.updateDescription;
	}

	/**
	 * Returns the translation key for the publish button label
	 * @returns {string} Translation key for publish button
	 */
	get publishButtonLabelKey() {
		return DISRUPTION_CONFIG[this.args.disruptionType]?.publishButtonText;
	}
}
