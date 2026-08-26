import Service, { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from "@glimmer/tracking";

/**
 *
 * Freddy Addon Service can be used to check if the current user is a copilot user.
 * Since multiple checks are required to determine if the user is a copilot user, this service can be used to centralize the checks.
 *
 * TODO:
 * Clean up activity for accessing freddy related features from this service instead of current Account / current User
 * as the freddy service require multiple combinations which can be handled in this service instead of having it in multiple routes and components
 */

const RTS_FALLBACK_MESSAGE_URL = 'gen-ai/rts-message';

export default class FreddyAddonService extends Service {
	@service currentAccount;
	@service currentUser;
	@service fetch;

	@tracked freddyGeneratedTextIds = {};

	setGeneratedTextId(featureType, id) {
		this.freddyGeneratedTextIds[featureType] = id;
	}

	getGeneratedTextId(featureType) {
		return this.freddyGeneratedTextIds[featureType] || null;
	}

	get isCopilotUser() {
		return this.currentAccount.isFreddyCopilotEnabled && this.currentUser.hasAbility('freddy_co_pilot');
	}

	get hasFreddyTranslationsEnabled() {
		return this.isCopilotUser && this.currentAccount.hasFreddyConfig("freddy_translations_enabled");
	}

	@(task(function* (messageId, callback) {
		const response = yield this.fetch.request(`${RTS_FALLBACK_MESSAGE_URL}?id=${messageId}`, {
			method: 'GET'
		}).catch(error => {
			console.error('Error fetching RTS message', error);
			if(typeof callback === 'function') {
				callback(error);
			}
			else {
				return error;
			}
		});

		if(typeof callback === 'function') {
			callback(response.message);
		}
		else {
			return response.message;
		}
	}).enqueue()) fetchRTSCachedMessage;

	@task(function* ({ path, payload }) {
		
		//example url - /metrics/translator/click
		yield this.fetch.request(`metrics${path}`, {
			method: 'POST',
			body: payload,
		}).catch((error) => {
			console.error(error);
		});
	}).enqueue() logMetricsApi;

	getTicketMetricsPayload(moduleId, feature, metricType) {
		return {
			module_name: 'Ticket',
			module_id: moduleId,
			feature_name: feature,
			event_type: 'click',
			metric_type: metricType
		};
	}	

}
