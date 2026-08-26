import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { association } from 'miragejs';
import { setProperties } from '@ember/object';
import { getImpactedServiceState, mapMajorIncidentTypeToSPServiceStatus } from 'freshservice/utils/modules/status-page/impacted-services';
import { getStatusPageWithComponents } from 'freshservice/tests/integration/helpers/status-page/index';
import { addTicketImpactedServicesEndpoint } from 'freshservice/tests/integration/helpers/status-page/incident';
import { INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP, SERVICE_STATUS_NAMES } from 'freshservice/constants/admin/status-page/common';

module('Unit | Utility | impacted-services', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		await addTicketImpactedServicesEndpoint(this);
		const ticket = this.server.create(
			'ticket',
			{
				type: 'Incident',
				status: 1,
				source: 2,
				priority: 2,
			},
			'withStatusPageRef'
		);
		this.server.createList(
			'associated-impacted-service',
			3,
			{
				ticketId: ticket.id,
				service: association(),
			}
		);
		const statusPage = await getStatusPageWithComponents(this);
		const associatedImpactedServices = await this.store.query(
			'associated-impacted-service',
			{ modulePlural: 'tickets', entityId: ticket.id }
		);
		setProperties(this, {
			associatedImpactedServices: associatedImpactedServices,
			statusPage: statusPage,
			ticket: ticket,
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});
	test('getImpactedServiceState test asserts', function (assert) {
		let result = getImpactedServiceState(
			[],
			[],
			true,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
		assert.equal(
			result,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP.NO_IMPACTED_SERVICES, 'It returns when theres no impacted services associated with ticket'
		);

		result = getImpactedServiceState(
			this.associatedImpactedServices,
			[],
			true,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
		assert.equal(
			result,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP.IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITH_PERM, 'It returns when some Impacted services but none of them have been configured in status page without permission'
		);

		result = getImpactedServiceState(
			this.associatedImpactedServices,
			[],
			false,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
		assert.equal(
			result,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP.IMPACTED_SERVICES_NOT_CONFIGURED_WITH_SP_WITHOUT_PERM, 'It returns when some impacted services have a status page display name with permission'
		);

		result = getImpactedServiceState(
			this.associatedImpactedServices,
			this.statusPage.components,
			true,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
		assert.equal(
			result,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP.IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITH_PERM, 'It returns when some impacted services have a status page display name with permission'
		);

		result = getImpactedServiceState(
			this.associatedImpactedServices,
			this.statusPage.components,
			false,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
		assert.equal(
			result,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP.IMPACTED_SERVICES_SOME_CONFIGURED_WITH_SP_WITHOUT_PERM, 'It returns when some impacted services have a status page display name without permission'
		);

		// Created impacted services with respect to service components count
		const impactedServices = this.server.createList(
			'associated-impacted-service',
			2,
			{
				ticketId: this.ticket.id,
				service: association(),
			}
		);
		result = getImpactedServiceState(
			impactedServices,
			this.statusPage.components,
			true,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP
		);
		assert.equal(
			result,
			INCIDENT_IMPACTED_SERVICES_COFIG_STATE_MSG_MAP.NOT_DISPLAY_BANNER_FOR_SERVICES, 'It returns when associated and impacted services are same'
		);
	});
	test('mapMajorIncidentTypeToSPServiceStatus returns PARTIAL_OUTAGE when type is falsy', function (assert) {
		assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(''), SERVICE_STATUS_NAMES.PARTIAL_OUTAGE);
		assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(null), SERVICE_STATUS_NAMES.PARTIAL_OUTAGE);
		assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(undefined), SERVICE_STATUS_NAMES.PARTIAL_OUTAGE);
	});

	test('mapMajorIncidentTypeToSPServiceStatus maps outage types to MAJOR_OUTAGE regardless of case, spaces, underscores, or hyphens', function (assert) {
		const variations = [
			'fulloutage', 'FullOutage', 'FULLOUTAGE',
			'full outage', 'full-outage', 'full_outage',
			'majoroutage', 'MajorOutage', 'MAJOROUTAGE',
			'major outage', 'major-outage', 'major_outage'
		];
		assert.expect(variations.length);
		variations.forEach(v => {
			assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(v), SERVICE_STATUS_NAMES.MAJOR_OUTAGE, `${v} → MAJOR_OUTAGE`);
		});
	});

	test('mapMajorIncidentTypeToSPServiceStatus maps performance degradation to PERFORMANCE_DEGRADED regardless of format', function (assert) {
		const variations = [
			'performancedegradation', 'PerformanceDegradation', 'PERFORMANCEDEGRADATION',
			'performance degradation', 'performance-degradation', 'performance_degradation'
		];
		assert.expect(variations.length);
		variations.forEach(v => {
			assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(v), SERVICE_STATUS_NAMES.PERFORMANCE_DEGRADED, `${v} → PERFORMANCE_DEGRADED`);
		});
	});

	test('mapMajorIncidentTypeToSPServiceStatus maps partial outage to PARTIAL_OUTAGE regardless of format', function (assert) {
		const variations = [
			'partialoutage', 'PartialOutage', 'PARTIALOUTAGE',
			'partial outage', 'partial-outage', 'partial_outage'
		];
		assert.expect(variations.length);
		variations.forEach(v => {
			assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(v), SERVICE_STATUS_NAMES.PARTIAL_OUTAGE, `${v} → PARTIAL_OUTAGE`);
		});
	});

	test('mapMajorIncidentTypeToSPServiceStatus maps operational to OPERATIONAL regardless of format', function (assert) {
		const variations = [
			'operational', 'operational-', 'operational_', ' operational '
		];
		assert.expect(variations.length);
		variations.forEach(v => {
			assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(v), SERVICE_STATUS_NAMES.OPERATIONAL, `${v} → OPERATIONAL`);
		});
	});

	test('mapMajorIncidentTypeToSPServiceStatus returns PARTIAL_OUTAGE for all other strings', function (assert) {
		const others = ['minorissue', 'latency', 'unknown', 'randomstring'];
		assert.expect(others.length);
		others.forEach(v => {
			assert.strictEqual(mapMajorIncidentTypeToSPServiceStatus(v), SERVICE_STATUS_NAMES.PARTIAL_OUTAGE, `${v} → PARTIAL_OUTAGE fallback`);
		});
	});

});
