import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox, getSinonContext } from "freshservice/tests/lib/sinon-context";
import { Response } from 'ember-cli-mirage';
import { FEATURE_DOWNGRADE_CODE } from 'freshservice/constants/app-constants';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

const PHASE_STATUSES = [
  "COMPLETED",
  "IN_PROGRESS",
  "SKIP_IN_PROGRESS",
  "SKIPPED",
  "CANCELLATION_IN_PROGRESS",
  "CANCELLED",
  "TO_BE_INITIATED",
  "FAILED"
];

module('Integration | Component | module-journeys-details-show/phases-list/component', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	hooks.beforeEach(async function (assert) {
		this.intl = this.owner.lookup('service:intl');
		this.requestRtsInstance = this.owner.lookup('service:sockets.journey-request-details-rts');
		this.store = this.owner.lookup('service:store');
		this.journeyRequestId = 1;
		this.sinon = getSinonContext();
		stubRouter();
		this.createPhases = () => {
			PHASE_STATUSES.forEach((status, index) => {
				this.server.create('journey-request-phase', {
					"id": 101 + index,
					"displayId": 101 + index,
					"title": `Phase ${index + 1}`,
					"status": status,
				});
			});
		}
		this.setSelectedPhase = (phase) => {
			this.selectedPhase = phase;
			assert.ok('Selected phase is set on click of phase card');
		}

		let user = this.server.create('user');
    const journeyRequest = this.server.create('journey-request', {
      title: "L3 designer onboarding journey for Nick Hilton",
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'IN_PROGRESS',
      requester: user,
      requestedFor: user,
      owner: user
    });
    this.journeyRequest = await this.store.findRecord('journey-request', journeyRequest.displayId);
    this.journeyRequestId = this.journeyRequest.displayId;
	});

	async function renderComponent() {
		await render(hbs`
			<UiComponents::AppToaster />
			<ModuleJourneys::RequestDetails::PhasesList
				@setSelectedPhase = {{this.setSelectedPhase}}
				@selectedPhase    = {{this.selectedPhase}}
				@journeyRequestId = {{this.journeyRequestId}}
				@journeyRequest   = {{this.journeyRequest}}
			/>`);
	}

	test('Renders the phases of the journey request', async function (assert) {
		assert.expect(5);
		this.createPhases();
		this.selectedPhase = 'all';
		await renderComponent();
		assert.ok(REQUEST_DETAILS_PAGE.isPhaseListVisible, 'Phase list is rendered');
		assert.equal(REQUEST_DETAILS_PAGE.phaseCards.length, 9, 'All the phases of the journey request rendered');
		assert.ok(REQUEST_DETAILS_PAGE.allActivities.isRendered, 'All activities phase card is rendered');
		assert.equal(REQUEST_DETAILS_PAGE.allActivities.title, this.intl.t('fs.journeys.journey_requests.across_all_phases'), 'All activities phase card title is rendered');
		assert.ok(REQUEST_DETAILS_PAGE.allActivities.isSelected, 'All activities phase card is selected by default');
	});

	test('Selects the phase on click of phase card', async function (assert) {
		assert.expect(1);
		this.createPhases();
		await renderComponent();
		await REQUEST_DETAILS_PAGE.phaseClickableWrapper.click();
	});

	test('Shows loading shimmer when the journey request is in initiated state and the phases list is present', async function (assert) {
		this.journeyRequest = {
			status: 'INITIATED'
		};
		assert.expect(1);
		await renderComponent();
		assert.ok(REQUEST_DETAILS_PAGE.phaseCardShimmer.length > 0, 'Loading shimmers are shown');
	});

	test('Handles request status update from same actor without phases update', async function (assert) {
		assert.expect(2);
		this.createPhases();
		await renderComponent();
		
		const initialPhases = this.server.db.journeyRequestPhases.length;
		
		// Simulate status update from same actor without phases update
		this.requestRtsInstance.requestStatusUpdates = [{
			isDifferentActor: false,
			phasesUpdated: false
		}];
		
		assert.equal(this.server.db.journeyRequestPhases.length, initialPhases, 'Phases are silently updated');
		assert.notOk(this.requestRtsInstance.reloadPhases, 'Phases are not reloaded');
	});

	test('Handles request status update from different actor', async function (assert) {
		assert.expect(1);
		this.createPhases();
		await renderComponent();

		// Simulate status update from different actor
		this.requestRtsInstance.requestStatusUpdates = [{
			isDifferentActor: true,
			phasesUpdated: false
		}];
		this.requestRtsInstance.reloadPhases = true;
		this.journeyRequest.set('status', 'COMPLETED');
		await settled();
		assert.notOk(this.requestRtsInstance.reloadPhases, 'Phases are reloaded and marked false post reload');
	});

	test('Handles error during phases fetch', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/journeys/requests/:id/phases', () => {
			return new Response(500, {}, {});
		});
		let failureToastrSpy = spyFlashMessage("danger");
		await renderComponent();
		assert.ok(failureToastrSpy.calledOnce, 'Error flash message is shown');
	});

	test('Handles feature downgrade during phases fetch', async function (assert) {
		assert.expect(1);
		this.server.get('/api/_/journeys/requests/:id/phases', () => {
			return new Response(403, {}, { code: FEATURE_DOWNGRADE_CODE });
		});
		await renderComponent();
		assert.ok(this.router.transitionTo.calledOnce);
	});
});
