import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import Service from '@ember/service';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';
import speedUpResolutionCardPage from 'freshservice/tests/pages/components/module-tickets/details/speed-up-resolution-card';
const DISPLAY_ID = 42;
const RESOLVED_TICKETS = 3;
const RESOLVED_CHANGES = 7;
const ROUTE_NAME = 'tickets.show';

class SpeedUpResolutionCardRouterStub extends Service {
	currentRoute = { name: ROUTE_NAME };

	transitionTo = sinon.spy();
}

module('Integration | Component | module-tickets/details/speed-up-resolution-card', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.setProperties({
			displayId: DISPLAY_ID,
			resolvedTicketsCount: RESOLVED_TICKETS,
			resolvedChangesCount: RESOLVED_CHANGES,
		});
	});

	async function renderCard() {
		await render(hbs`
			<ModuleTickets::Details::SpeedUpResolutionCard
				@displayId={{this.displayId}}
				@resolvedTicketsCount={{this.resolvedTicketsCount}}
				@resolvedChangesCount={{this.resolvedChangesCount}}
			/>
		`);
	}

	test('it renders RenderReactComponent for speed-up resolution card with map selector and passes reactCardProps derived from resolved counts and callbacks', async function (assert) {
		const reactStub = new StubReactComponent();
		await renderCard.call(this);

		assert.ok(speedUpResolutionCardPage.isVisible, 'RenderReactComponent mount is visible');
		assert.strictEqual(reactStub.capturedProps.similarTicketsCount, RESOLVED_TICKETS, 'similarTicketsCount comes from @resolvedTicketsCount');
		assert.strictEqual(reactStub.capturedProps.relatedChangesCount, RESOLVED_CHANGES, 'relatedChangesCount comes from @resolvedChangesCount');
		assert.strictEqual(typeof reactStub.capturedProps.onOpenSlider, 'function', 'onOpenSlider is a function');
		assert.strictEqual(typeof reactStub.capturedProps.onLaunchSimilarTickets, 'function', 'onLaunchSimilarTickets is wired');
		assert.strictEqual(typeof reactStub.capturedProps.onLaunchRelatedChanges, 'function', 'onLaunchRelatedChanges is wired');
		reactStub.restore();
	});

	test('[TC-61827099] openCopilotSlider calls details-pane-manager.openCopilotSidebar', async function (assert) {
		const RealDetailsPaneManager = this.owner.factoryFor('service:details-pane-manager').class;

		class DetailsPaneManagerStub extends Service {
			openCopilotSidebar = sinon.spy();
		}

		this.owner.unregister('service:details-pane-manager');
		this.owner.register('service:details-pane-manager', DetailsPaneManagerStub);

		const reactStub = new StubReactComponent();

		await renderCard.call(this);

		reactStub.capturedProps.onOpenSlider();
		assert.ok(this.owner.lookup('service:details-pane-manager').openCopilotSidebar.calledOnce);

		reactStub.restore();
		this.owner.unregister('service:details-pane-manager');
		this.owner.register('service:details-pane-manager', RealDetailsPaneManager);
	});

	test('[TC-61827100] it calls router.transitionTo for similar tickets to resolved tab and associations tabs when launch callbacks run', async function (assert) {
		const reactStub = new StubReactComponent();

		this.owner.unregister('service:router');
		this.owner.register('service:router', SpeedUpResolutionCardRouterStub);

		const router = this.owner.lookup('service:router');

		await renderCard.call(this);

		const { onLaunchSimilarTickets, onLaunchRelatedChanges } = reactStub.capturedProps;

		onLaunchSimilarTickets();
		assert.deepEqual(router.transitionTo.firstCall.args, [
			ROUTE_NAME,
			DISPLAY_ID,
			{ queryParams: { current_tab: 'related_tickets', similar_tickets_tab: 'resolved' } },
		]);

		onLaunchRelatedChanges();
		assert.ok(router.transitionTo.calledTwice);
		assert.deepEqual(router.transitionTo.secondCall.args, [
			ROUTE_NAME,
			DISPLAY_ID,
			{ queryParams: { current_tab: 'associations' } },
		]);
		reactStub.restore();
	});
});
