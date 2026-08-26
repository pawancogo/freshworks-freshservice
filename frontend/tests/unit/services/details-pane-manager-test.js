import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';
import * as runloop from '@ember/runloop';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { COPILOT_SIDEBAR_OPEN_LS } from 'freshservice/services/copilot-sidebar';

const WIDE_BREAKPOINT_PX = 1700;
const NARROW_BREAKPOINT_PX = 1200;

module('Unit | Service | details-pane-manager', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	let service;
	let ticketDetailsSidebar;
	let copilotSidebar;
	let wrap;

	hooks.beforeEach(function () {
		wrap = document.createElement('div');
		wrap.id = 'wrap';
		wrap.setAttribute('role', 'main');
		document.body.appendChild(wrap);

		const currentUser = this.owner.lookup('service:current-user');
		set(currentUser, 'userData.copilot_sidebar_enabled_for_addon', true);
		getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(true);

		service = this.owner.lookup('service:details-pane-manager');
		ticketDetailsSidebar = service.ticketDetailsSidebar;
		copilotSidebar = service.copilotSidebar;
		service.wrap = wrap;

		ticketDetailsSidebar.showSidebar = true;
		copilotSidebar.isOpen = false;
		copilotSidebar.moduleName = null;
		copilotSidebar.model = null;
		service.moduleName = null;
		window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
	});

	test('isWideLayout is false when window is narrower than 1600px', function (assert) {
		assert.expect(1);
		getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
		assert.false(service.isWideLayout);
	});

	test('isWideLayout is true when window is at least 1600px', function (assert) {
		assert.expect(1);
		getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
		assert.true(service.isWideLayout);
	});

	test('[TC-61826778] Verify default pane visibility for new ticket on big screens', async function (assert) {
		assert.expect(2);
		getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
		service.moduleName = 'ticket';
		ticketDetailsSidebar.showSidebar = false;
		copilotSidebar.isOpen = false;

		service.setInitialPaneStates();
		await new Promise((resolve) => runloop.next(resolve));

		assert.true(ticketDetailsSidebar.showSidebar, 'properties pane is visible by default on big screens');
		assert.true(copilotSidebar.isOpen, 'Freddy pane is visible by default on big screens');
	});

	test('[TC-61826776] Verify default pane visibility on big screens for first time after slider launch', function (assert) {
		assert.expect(1);
		getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
		service.moduleName = 'ticket';
		window.localStorage.removeItem(COPILOT_SIDEBAR_OPEN_LS);
		copilotSidebar.isOpen = false;

		service.setInitialPaneStates();

		assert.true(copilotSidebar.isOpen, 'first-time big-screen load opens Freddy pane by default');
	});


	test('alternateBothPanes opens copilot and hides properties when both were visible', function (assert) {
		assert.expect(2);
		const copilotSidebarService = service.copilotSidebar;
		const ticketDetailsSidebarService = service.ticketDetailsSidebar;
		copilotSidebarService.isOpen = false;
		ticketDetailsSidebarService.showSidebar = true;
		service.alternateBothPanes();

		assert.true(copilotSidebarService.isOpen);
		assert.false(ticketDetailsSidebarService.showSidebar);
	});

	test('alternateBothPanes closes copilot and opens properties in the alternate state', function (assert) {
		assert.expect(2);
		const copilotSidebarService = service.copilotSidebar;
		const ticketDetailsSidebarService = service.ticketDetailsSidebar;
		copilotSidebarService.isOpen = true;
		ticketDetailsSidebarService.showSidebar = false;
		service.alternateBothPanes();

		assert.false(copilotSidebarService.isOpen);
		assert.true(ticketDetailsSidebarService.showSidebar);
	});

	test('resetPaneStates removes copilot layout class, clears module scope, and shows properties', function (assert) {
		assert.expect(8);
		assert.ok(wrap, 'wrap element should exist');
		assert.ok(service?.wrap, 'service.wrap should be set');

		const sandbox = getSinonContext();
		const wrapEl = service.wrap;
		wrapEl.classList.add('copilot-sidebar-visible');
		const ticketModel = { id: 42, workspaceId: 8 };
		service.moduleName = 'ticket';
		service.model = ticketModel;
		copilotSidebar.moduleName = 'ticket';
		copilotSidebar.model = ticketModel;
		ticketDetailsSidebar.showSidebar = false;

		const classToggleSpy = sandbox.spy(wrapEl.classList, 'toggle');

		service.resetPaneStates();
		assert.true(classToggleSpy.calledWith('copilot-sidebar-visible', false));
		assert.strictEqual(service.moduleName, null);
		assert.strictEqual(service.model, null);
		assert.strictEqual(copilotSidebar.moduleName, null);
		assert.strictEqual(copilotSidebar.model, null);
		assert.true(ticketDetailsSidebar.showSidebar);
	});

	test('setInitialPaneStates copies model to copilot sidebar', function (assert) {
		assert.expect(1);
		getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
		const sandbox = getSinonContext();
		sandbox.stub(copilotSidebar, 'toggleSidebar');
		sandbox.stub(copilotSidebar, 'getOpenStateFromLS').returns(true);
		sandbox.stub(ticketDetailsSidebar, 'expandSidebarIfCollapsed');
		const ticketModel = { id: 99, workspaceId: 3 };
		service.moduleName = 'ticket';
		service.model = ticketModel;
		service.setInitialPaneStates();
		assert.strictEqual(copilotSidebar.model, ticketModel);
	});

	test('onWindowResize debounces and applies pane state updates', function (assert) {
		assert.expect(1);
		service.moduleName = 'ticket';
		getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
		const sandbox = getSinonContext();
		sandbox.stub(runloop, 'debounce').callsFake((target, fn) => fn.call(target));

		service.onWindowResize();

		assert.strictEqual(copilotSidebar.moduleName, 'ticket', 'debounced update invokes setInitialPaneStates');
	});

	test('onWindowResize ignores script-dispatched resize (isTrusted false)', function (assert) {
		assert.expect(1);
		const sandbox = getSinonContext();
		const debounceStub = sandbox.stub(runloop, 'debounce');
		service.moduleName = 'ticket';

		service.onWindowResize({ isTrusted: false });

		assert.true(debounceStub.notCalled, 'synthetic resize must not schedule debounced setInitialPaneStates');
	});

	test('[TC-61826777] Verify Properties pane visibility when Freddy is closed on big screens', function (assert) {
		assert.expect(3);
		getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
		ticketDetailsSidebar.showSidebar = false;
		copilotSidebar.isOpen = false;

		service.toggleCopilotSidebar();

		assert.true(ticketDetailsSidebar.showSidebar, 'properties rail is forced open in wide layout');
		assert.true(copilotSidebar.isOpen, 'copilot opens when it was closed');
		service.toggleCopilotSidebar();
		assert.false(copilotSidebar.isOpen, 'copilot closes on second wide-layout toggle');
	});

	test('toggleCopilotSidebar from CTA opens copilot on wide layout', function (assert) {
		assert.expect(2);
		getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
		ticketDetailsSidebar.showSidebar = false;
		copilotSidebar.isOpen = false;

		service.toggleCopilotSidebar();

		assert.true(ticketDetailsSidebar.showSidebar, 'properties forced open');
		assert.true(copilotSidebar.isOpen, 'copilot opens');
	});

	test('toggleCopilotSidebar from CTA opens copilot on narrow when properties visible', function (assert) {
		assert.expect(2);
		getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
		ticketDetailsSidebar.showSidebar = true;
		copilotSidebar.isOpen = false;

		service.toggleCopilotSidebar();

		assert.true(copilotSidebar.isOpen);
		assert.false(ticketDetailsSidebar.showSidebar, 'narrow: single visible rail is copilot');
	});

	test('handleCopilotSidebarClose closes copilot rail', function (assert) {
		assert.expect(1);
		copilotSidebar.isOpen = true;
		ticketDetailsSidebar.showSidebar = true;

		service.handleCopilotSidebarClose();

		assert.false(copilotSidebar.isOpen, 'copilot rail is closed');
	});

	test('[TC-61826772] Verify Properties pane visibility when Freddy is closed on small screens', function (assert) {
		assert.expect(2);
		getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
		ticketDetailsSidebar.showSidebar = false;
		copilotSidebar.isOpen = true;
		let expandCalled = false;
		const originalExpand = ticketDetailsSidebar.expandSidebarIfCollapsed;
		ticketDetailsSidebar.expandSidebarIfCollapsed = () => {
			expandCalled = true;
		};

		service.handleCopilotSidebarClose();
		ticketDetailsSidebar.expandSidebarIfCollapsed = originalExpand;

		assert.false(copilotSidebar.isOpen, 'copilot is closed');
		assert.true(expandCalled, 'properties expand path is invoked');
	});

	test('[TC-61826773] Verify default pane visibility for new ticket on small screens', async function (assert) {
		assert.expect(2);
		getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
		service.moduleName = 'ticket';
		ticketDetailsSidebar.showSidebar = false;
		copilotSidebar.isOpen = true;

		service.setInitialPaneStates();
		await new Promise((resolve) => runloop.next(resolve));

		assert.true(ticketDetailsSidebar.showSidebar, 'properties pane is visible by default on small screens');
		assert.false(copilotSidebar.isOpen, 'Freddy pane is hidden by default on small screens');
	});

	test('handleCopilotSidebarClose does not expand properties when already visible', function (assert) {
		assert.expect(1);
		ticketDetailsSidebar.showSidebar = true;
		let expandCalled = false;
		const originalExpand = ticketDetailsSidebar.expandSidebarIfCollapsed;
		ticketDetailsSidebar.expandSidebarIfCollapsed = () => {
			expandCalled = true;
		};

		service.handleCopilotSidebarClose();
		ticketDetailsSidebar.expandSidebarIfCollapsed = originalExpand;

		assert.false(expandCalled, 'no expand call when properties are already visible');
	});

	test('[TC-61826770] Verify default pane visibility on small screens', function (assert) {
		assert.expect(2);
		getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
		copilotSidebar.isOpen = true;
		const expandSidebarSpy = getSinonContext().spy(ticketDetailsSidebar, 'expandSidebarIfCollapsed');

		service.expandTicketDetailsSidebarIfCollapsed();

		assert.true(expandSidebarSpy.calledOnce, 'properties expand handler is invoked');
		assert.false(copilotSidebar.isOpen, 'copilot closes in narrow layout');
	});

	module('openCopilotSidebar', function () {
		test('wide layout: opens copilot when closed', function (assert) {
			getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
			service.openCopilotSidebar();
			assert.true(copilotSidebar.isOpen);
			assert.true(ticketDetailsSidebar.showSidebar);
		});

		test('wide layout: keeps copilot open when already open', function (assert) {
			getSinonContext().replaceGetter(window, 'innerWidth', () => WIDE_BREAKPOINT_PX);
			copilotSidebar.isOpen = true;
			service.openCopilotSidebar();
			assert.true(copilotSidebar.isOpen);
		});

		test('narrow layout: opens copilot when closed (properties visible)', function (assert) {
			getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
			ticketDetailsSidebar.showSidebar = true;
			service.openCopilotSidebar();
			assert.true(copilotSidebar.isOpen);
			assert.false(ticketDetailsSidebar.showSidebar);
		});

		test('narrow layout: opens copilot when both panes are closed', function (assert) {
			getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
			ticketDetailsSidebar.showSidebar = false;
			copilotSidebar.isOpen = false;
			service.openCopilotSidebar();
			assert.true(copilotSidebar.isOpen);
			assert.false(ticketDetailsSidebar.showSidebar);
		});

		test('narrow layout: no-op when copilot already open', function (assert) {
			getSinonContext().replaceGetter(window, 'innerWidth', () => NARROW_BREAKPOINT_PX);
			copilotSidebar.isOpen = true;
			service.openCopilotSidebar();
			assert.true(copilotSidebar.isOpen);
		});

		test('does nothing when copilot is disabled', function (assert) {
			service.currentUser.isCopilotSidebarEnabled.returns(false);
			service.openCopilotSidebar();
			assert.false(copilotSidebar.isOpen);
		});
	});

	test('willDestroy resets panes when copilot sidebar is enabled', function (assert) {
		assert.expect(6);
		const sandbox = getSinonContext();
		const removeListenerStub = sandbox.stub(window, 'removeEventListener');

		const ticketModel = { id: 1, workspaceId: 10 };
		service.model = ticketModel;
		copilotSidebar.model = ticketModel;
		service.moduleName = 'ticket';
		copilotSidebar.moduleName = 'ticket';
		ticketDetailsSidebar.showSidebar = false;
		service.wrap.classList.add('copilot-sidebar-visible');

		service.willDestroy();

		assert.true(removeListenerStub.called, 'resize listener is removed');
		assert.strictEqual(service.moduleName, null, 'pane manager module scope cleared');
		assert.strictEqual(service.model, null, 'pane manager model cleared');
		assert.strictEqual(copilotSidebar.moduleName, null, 'copilot module scope cleared');
		assert.strictEqual(copilotSidebar.model, null, 'copilot model cleared');
		assert.true(ticketDetailsSidebar.showSidebar, 'properties rail restored');
		removeListenerStub.restore();
	});

	test('willDestroy skips listener removal and pane reset when copilot addon is off', function (assert) {
		assert.expect(3);
		const sandbox = getSinonContext();
		const removeListenerStub = sandbox.stub(window, 'removeEventListener');
		const currentUser = this.owner.lookup('service:current-user');
		set(currentUser, 'userData.copilot_sidebar_enabled_for_addon', false);

		service.moduleName = 'ticket';
		copilotSidebar.moduleName = 'ticket';
		copilotSidebar.model = null;
		ticketDetailsSidebar.showSidebar = false;

		service.willDestroy();

		assert.false(removeListenerStub.called, 'no resize teardown when copilot sidebar addon is disabled');
		assert.strictEqual(service.moduleName, 'ticket', 'pane manager scope unchanged (resetPaneStates did not run)');
		assert.strictEqual(copilotSidebar.moduleName, 'ticket', 'copilot module scope unchanged');

		removeListenerStub.restore();
	});
});
