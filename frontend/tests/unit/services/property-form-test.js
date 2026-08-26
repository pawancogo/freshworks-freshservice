import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { next as runNext } from '@ember/runloop';
import sinon from 'sinon';

module('Unit | Service | property-form', function(hooks) {
	setupTest(hooks);

	hooks.afterEach(function() {
		sinon.restore();
	});

	test('triggerValidationFailure fires validationFailure and expands sidebar only on ticket show route', function(assert) {
		const propertyForm = this.owner.lookup('service:propertyForm');
		const router = this.owner.lookup('service:router');
		const currentUser = this.owner.lookup('service:current-user');
		const ticketDetailsSidebar = this.owner.lookup('service:ticket-details-sidebar');
		// details-pane-manager#expandTicketDetailsSidebarIfCollapsed always calls this; plain method — instance spy works (unlike @action on native class).
		const expandSpy = sinon.spy(ticketDetailsSidebar, 'expandSidebarIfCollapsed');
		const onValidationFailure = sinon.spy();
		sinon.stub(currentUser, 'isCopilotSidebarEnabled').returns(true);

		let currentRouteName = 'tickets.show.index';
		sinon.replaceGetter(router, 'currentRouteName', () => currentRouteName);

		propertyForm.on('validationFailure', onValidationFailure);

		propertyForm.triggerValidationFailure();

		assert.ok(onValidationFailure.calledOnceWith(true), 'emits validationFailure with true');
		assert.ok(expandSpy.calledOnce, 'expands sidebar when route matches tickets.show');

		onValidationFailure.resetHistory();
		expandSpy.resetHistory();
		currentRouteName = 'changes.show.index';
		propertyForm.triggerValidationFailure();

		assert.ok(onValidationFailure.calledOnceWith(true), 'still emits validationFailure off ticket route');
		assert.notOk(expandSpy.called, 'does not expand sidebar when not on ticket show route');

		propertyForm.off('validationFailure', onValidationFailure);
	});

	test('triggerValidationFailure expands properties rail on ticket show route after run.next', async function(assert) {
		const propertyForm = this.owner.lookup('service:propertyForm');
		const router = this.owner.lookup('service:router');
		const currentUser = this.owner.lookup('service:current-user');
		const ticketDetailsSidebar = this.owner.lookup('service:ticket-details-sidebar');
		const copilotSidebar = this.owner.lookup('service:copilot-sidebar');
		const detailsPaneManager = this.owner.lookup('service:details-pane-manager');

		sinon.stub(currentUser, 'isCopilotSidebarEnabled').returns(true);
		sinon.replaceGetter(router, 'currentRouteName', () => 'tickets.show.index');
		sinon.replaceGetter(detailsPaneManager, 'isWideLayout', () => false);
		ticketDetailsSidebar.showSidebar = false;
		copilotSidebar.isOpen = true;

		propertyForm.triggerValidationFailure();
		await new Promise((resolve) => runNext(resolve));

		assert.true(ticketDetailsSidebar.showSidebar, 'properties pane expands');
		assert.false(copilotSidebar.isOpen, 'narrow layout closes copilot when expanding properties for validation');
	});

});
