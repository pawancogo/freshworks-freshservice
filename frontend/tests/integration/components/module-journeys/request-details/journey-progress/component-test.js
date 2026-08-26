import { module, test } from 'qunit';
import { waitFor } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
// import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import REQUEST_DETAILS_PAGE from 'freshservice/tests/pages/components/module-journey/details';
const PHASE_STATUSES = ['not_started', 'in_progress', 'completed', 'cancelled'];

module('Integration | Component | module-journeys-details-show/journey-progress/component', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
		// TODO: update with the correct privileges and feature flags
		// stubCurrentUser({
		//   privileges: ['view_tickets'],
		// });

    this.journeyRequestId = 1;
    let user = this.server.create('user');
    PHASE_STATUSES.forEach((status, index) => {
			this.server.create('journey-request-phase', {
				"displayId": 101 + index,
				"title": `Phase ${index + 1}`,
				"status": status,
			});
		});
    this.journeyRequest = this.server.create('journey-request', {
      title: 'Journey Request 1',
      displayId: 1,
      humanDisplayId: '#JNY-101',
      status: 'in_progress',
      requester: user,
      requestedFor: user,
      owner: user
    });

	});

	async function renderComponent() {
		await render(hbs`
			<ModuleJourneys::RequestDetails::JourneyProgress
        @isSidebarOpen          = {{this.showSidebar}}
        @journeyRequest         = {{this.journeyRequest}}
        @journeyRequestId       = {{this.journeyRequestId}}
        @addInteractivityBeacon = {{true}}
        @isRequestLoading 			= {{this.loadJourneyRequestDetails.isRunning}}
		/>`);
	}

	test('Renders the Journey Progress component (Phases and Activity List)', async function (assert) {
		assert.expect(3);

		await renderComponent();
    assert.ok(REQUEST_DETAILS_PAGE.isPhaseListVisible, 'Phase list is visible');
    assert.ok(REQUEST_DETAILS_PAGE.isActivityListVisible, 'Activity list is visible');
    await waitFor('[data-test-id="phase-list"]');
    await REQUEST_DETAILS_PAGE.phaseCards.objectAt(1).clickPhase();
    assert.ok(REQUEST_DETAILS_PAGE.phaseCards.objectAt(1).isSelected, '1st Phase card is selected');
	});

});
