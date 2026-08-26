import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import Service from '@ember/service';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';
import openCopilotSidebarCardPage from 'freshservice/tests/pages/components/module-tickets/details/related-tickets/open-copilot-sidebar-card';

module('Integration | Component | module-tickets/details/related-tickets/open-copilot-sidebar-card', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		const sandbox = getSinonContext();
		this._realDetailsPaneManager = this.owner.factoryFor('service:details-pane-manager').class;

		class DetailsPaneManagerStub extends Service {
			openCopilotSidebar = sandbox.spy();
		}

		this.owner.unregister('service:details-pane-manager');
		this.owner.register('service:details-pane-manager', DetailsPaneManagerStub);
	});

	test('it wires RenderReactComponent to ticket-details open copilot sidebar card map with onOpenSlider and lifecycle callback', async function (assert) {
		assert.expect(3);
		this._reactStub = new StubReactComponent();

		await render(hbs`
			<ModuleTickets::Details::RelatedTickets::OpenCopilotSidebarCard
				@copilotSidebarEnabled={{true}}
				@isResolvedTab={{true}}
				@resolvedSimilarCount={{1}}
			/>
		`);

		assert.ok(openCopilotSidebarCardPage.isVisible, 'RenderReactComponent mount is visible when container rules pass');
		assert.strictEqual(typeof this._reactStub.capturedProps.onOpenSlider, 'function', 'Passes onOpenSlider callback');

		this._reactStub.capturedProps.onOpenSlider();
		const detailsPaneManager = this.owner.lookup('service:details-pane-manager');
		assert.ok(detailsPaneManager.openCopilotSidebar.calledOnce, 'onOpenSlider delegates to details-pane-manager.openCopilotSidebar');
	});
});
