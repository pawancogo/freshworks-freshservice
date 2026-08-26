import Service, { inject as service } from '@ember/service';
import { camelize } from '@ember/string';

/**
 * Service for tracking Ticket Field Suggester (TFS) metrics
 * Handles logging of TFS field acceptance events
 */
export default class TicketFieldSuggesterMetricsService extends Service {
	@service currentAccount;
	@service('freddy.addon') freddyAddons;

	/**
	 * Track TFS (Ticket Field Suggester) acceptance metrics
	 * Sends events to track which individual TFS suggested fields were accepted as-is
	 * @param {Object} modelSchema - The model schema with submitted values
	 * @param {Object} suggestedFields - Object containing suggested field values
	 * @param {boolean} showFieldsSuggestion - Whether TFS suggestions were shown
	 * @param {string} module - The module name (e.g., 'ticket')
	 */
	trackTfsAcceptanceMetrics(modelSchema, suggestedFields, showFieldsSuggestion, module) {
		// Only track for ticket module and when TFS suggestions were shown
		if (module !== 'ticket' ||
			!showFieldsSuggestion ||
			Object.keys(suggestedFields).length === 0) {
			return;
		}

		// Track individual field acceptance
		const fieldsToTrack = ['group_id', 'category', 'priority', 'impact', 'urgency'];

		for (const fieldName of fieldsToTrack) {
			if (this.isTfsFieldAcceptedAsIs(modelSchema, suggestedFields, fieldName)) {
				const metricType = `${fieldName === 'group_id' ? 'group' : fieldName}_accepted`;
				const payload = this.freddyAddons.getTicketMetricsPayload(
					modelSchema.displayId,
					'ticket_field_suggester',
					metricType
				);
				this.freddyAddons.logMetricsApi.perform({ path: '/ticket_field_suggester/click', payload });
			}
		}
	}

	/**
	 * Check if a TFS suggestion for a single field was accepted as-is
	 * @param {Object} modelSchema - The model schema with submitted values
	 * @param {Object} suggestedFields - Object containing suggested field values
	 * @param {string} fieldName - The field name to check
	 * @returns {boolean} True if the field had a suggestion and was accepted as-is
	 */
	isTfsFieldAcceptedAsIs(modelSchema, suggestedFields, fieldName) {
		const suggestedValue = suggestedFields[fieldName];
		
		if (suggestedValue === undefined || suggestedValue === null) {
			return false; // No suggestion for this field
		}
		
		const currentValue = modelSchema[camelize(fieldName)];
		// eslint-disable-next-line eqeqeq
		return currentValue == suggestedValue;
	}
}
