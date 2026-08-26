import { capitalize } from '@ember/string';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import DS from 'ember-data';
import { memberAction } from 'ember-api-actions';
import { attr, belongsTo, hasMany } from '@ember-data/model';
import { reads } from 'macro-decorators';
import { ALERT_STATES } from 'freshservice/constants/ams/common';
import { ALERT_ID_PREFIX, INCIDENT_ID_PREFIX } from 'freshservice/constants/app-constants';



const { Model } = DS;

export default class AlertModel extends Model {
	@service intl;
	@service moment;

	/**
	 * @description: Short description of the alert
	 * @type: String
	 */
	@attr('string') message;

	/**
	 * @description: Subject of the alert
	 * @type: String
	 */
	@attr('string', { defaultValue: '--' }) subject;

	/**
	 * @description: Detailed description of the alert
	 * @type: String
	 */
	@attr('string') description;

	/**
	 * @description Severity status of the alert
	 * @possible_values: 'ok' | 'warning' | 'error' | 'critical'
	 * @type: String
	 */
	@attr('string') severity;

	/**
	 * @description: Last updated date of the alert in ISO format
	 * @type: Date
	 */
	@attr('date', { readOnly: true }) updatedAt;

	/**
	 * @description: created_at is mapped to Occurrence Time of the alert in ISO format
	 * @type: Date
	 */
	@attr('date', { readOnly: true }) occurrenceTime;

	@reads('occurrenceTime') createdAt;

	/**
	 * @description: Id of the incident, associated with the alert
	 * @type: Number
	 */
	@attr('number') incidentId;

	/**
 * @description: humanDisplayId of the incident, associated with the alert
 * @type: String
 */
	@attr('string', { readOnly: true }) incidentDisplayId;

	/**
	 * @description: Name of the host that created the alert.
	 * @type: String
	 * @default: '--'
	 */
	@attr('string', { defaultValue: '--' }) resource;

	/**
	 * @description: Id of the asset that created the alert.
	 * @type: String
	 * @default: '--'
	 */
	@attr('string') resourceAssetId;

	/**
	 * @description: List of impacting business services
	 */
	@attr() businessService;

	/**
	 * @description: Count of notes assoicated to alerts
	 */
	@attr('number') notesCount;

	/**
	 * @description: List of associated tags
	 */
	@attr('raw', {
		defaultValue() {
			return A([]);
		}
	}) tags;

	/**
	 * @description: Additional info about the alert sent from the system
	 */
	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) additionalInfo;

	/**
	 * @description: IP address of the alert sender
	 * @type: String
	 *
	 */
	@attr('string', { defaultValue: '--' }) ipAddress;

	/**
	 * @description: Metric Name name of the alert
	 * @type: String
	 * @default: '--'
	 */
	@attr('string', { defaultValue: '--' }) metricName;

	/**
	 * @description: Metric value of the alert
	 * @type: String
	 * @default: '--'
	 */
	@attr('string', { defaultValue: '-' }) metricValue;

	/**
	 * @description: Current state of the incoming alert
	 * @type: String
	 * @possible_values : 'open' | 'resolved' | 'reopen'
	 */
	@attr('string') state;

	/**
	 * @description: Current metric_value of the incoming alert
	 * @type: String
	 * @default: '--'
	 */
	@attr('string', { defaultValue: '-' }) metric_value;

	/**
	 * @description: Group key of the alert
	 * @type: String
	 * @default: '--'
	 */
	@attr('string', { defaultValue: '-' }) alertGroupKey;

	/**
	 * @description: Node of the alert
	 * @type: String
	 * @default: '--'
	 */
	@attr('string', { defaultValue: '-' }) node;

	/**
	 * @description: Acknowledged by user id of alert
	 * @type: String
	 * @default: '--'
	 */
	@attr('number') acknowledgedBy;

	/**
	 * @description: Acknowledged at time of alert
	 * @type: Date
	 * @default: '--'
	 */
	@attr('date', { readOnly: true }) acknowledgedAt;

	/**
	 * @description: * @description: Source Name associated to Alert
	 * @type: String
	 */
	@attr('string', { defaultValue: '-' }) sourceName;

	/**
	 * @description: Associated Source Id
	 * @type: Number
	 */
	@attr('number') sourceId;

	/**
	 * @description: * @description: Integration Id associated to Alert
	 * @type: number
	 */
	@attr('number') integrationId;

	/**
	 * @description: * @description: Integration Name associated to Alert
	 * @type: String
	 */
	@attr('string', { defaultValue: '-' }) integrationName;

	/**
	 * @description: Asset associated to alert
	 * @type: number
	 */
	@attr('number') assetId;

	/**
	 * @description: Asset associated to workspace
	 * @type: number
	 */
	@attr('number') workspaceId;

	/**
	 * @description: Channel type associated to Alert
	 * @type: String
	 */
	@attr('string', { defaultValue: '-' }) channel;


	/**
	 * @description: Source of Alert - System or Freddy
	 * @type: String
	 */
	@attr('string') incidentAttachedBy;

	@hasMany('service') assets;

	@attr('raw') businessServiceIds;

	get businessServiceIdArray() {
		const ids = (this.businessServiceIds || []).map(bs => bs.id);
		return ids || [];
	}

	@attr('string', { defaultValue: 'incident' }) incidentType;

	/**
	 * @description: Status of the alert(archived or not)
	 * @type: Boolean
	 */
	@attr('boolean', { defaultValue: false }) archived;

	/**
	 * @description: Status of the alert(suppressed or not)
	 * @type: Boolean
	 */
	@attr('boolean', { defaultValue: false }) suppressed;

	@belongsTo('workspace', { async: true }) workspace;

	@attr('raw', {
		defaultValue() {
			return {};
		}
	}) customFields;

	// '123' --> '#Alert-123'
	get displayId() {
		return `${ALERT_ID_PREFIX}${this.id}`;
	}

	get humanDisplayId() {
		return `${ALERT_ID_PREFIX}${this.id}`;
	}

	// handling here instead of handling in css, since :first-letter pseudo class is not consistent in Firefox
	get formattedSubject() {
		let subject = this.subject;
		const pattern = /(?:https?:\/\/|www\.)\S+/;
		if (subject) {
			subject = pattern.test(subject.toLowerCase()) ? subject : capitalize(subject);
		}
		return subject;
	}

	/**
	 * Using in list page hovercard.
	 */
	get descriptionText() {
		return this.subject;
	}

	/**
	 *  @description: Formatted state values for UI
	 *  @possible_values : 'active' | 'resolved' | 'manually resolved'
	 */
	get formattedState() {
		let state = this.state;
		return state ? this.intl.t(ALERT_STATES[state]) : null;
	}

	// '89766' --> '#INC-89766'
	get formattedIncidentId() {
		const incidentId = this.incidentId;
		const incidentDisplayId = this.incidentDisplayId;
		return incidentDisplayId ? `#${incidentDisplayId}` : (incidentId ? `${INCIDENT_ID_PREFIX}${incidentId}` : null);
	}


	/**
	 * @type: GET
	 * @url: '/alerts/:id/logs'
	 * @description: Fetches logs for the given alert
	 */
	get fetchLogs() {
		return memberAction({
			path: 'logs',
			type: 'get',
			urlType: 'findRecord'
		})
	}

	/**
	 * @type: PUT
	 * @url: '/alerts/:id/detach'
	 * @description: Detach associated alert from incident
	 */
	get detachAlertFromIncident() {
		return memberAction({
			path: 'detach',
			type: 'put',
			urlType: 'findRecord'
		})
	}

	/**
	 * @type: PUT
	 * @url: '/alerts/:id/attach'
	 * @description: Attach alert to an incident
	 */
	get attachAlertToIncident() {
		return memberAction({
			path: 'attach',
			type: 'put',
			urlType: 'findRecord'
		})
	}

	/**
	 * @type: GET
	 * @url: '/alerts/:id/services'
	 * @description: Fetches services for the given alert
	 */
	fetchServices = memberAction({
		path: 'services',
		type: 'get',
		urlType: 'findRecord'
	})

	/**
	 * @type: GET
	 * @url: '/alerts/:id/ticket'
	 * @description: Fetches tickets for the given alert
	 */
	fetchTickets = memberAction({
		path: 'ticket?include=stats',
		type: 'get',
		urlType: 'findRecord',
	})

	unarchiveAlert = memberAction({
		path: 'unarchive',
		type: 'put',
	})

	/**
	 * @type: PUT
	 * @url: '/alerts/:id/suppress'
	 * @description: Suppress the alert
	 */
	supress = memberAction({
		path: 'suppress',
		type: 'put',
	})

	/**
	 * @type: PUT
	 * @url: '/alerts/:id/unsuppress'
	 * @description: Unsuppress the alert
	 */
	unsupress = memberAction({
		path: 'unsuppress',
		type: 'put',
	})
}
