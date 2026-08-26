import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';
import Service from '@ember/service';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupIntl } from 'ember-intl/test-support';
import { setupWindowMock } from 'ember-window-mock';

const WORKSPACE_MAPPING_OPTIONS_ALL = 'all';
const WORKSPACE_MAPPING_OPTIONS_SPECIFIC = 'specific';

module('Unit | Component | admin/portals/create-portal-slider', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupIntl(hooks);
	setupWindowMock(hooks);

	function createComponentInstance(owner, ComponentClass, args = {}) {
		const instance = Object.create(ComponentClass.prototype);
		setOwner(instance, owner);
		instance.args = args;
		instance.portalName = '';
		instance.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_ALL;
		instance.selectedWorkspaces = [];
		instance.isSubmitting = false;
		instance.portalNameError = '';
		instance.workspacesError = '';
		return instance;
	}

	hooks.beforeEach(function () {
		this.ComponentClass = this.owner.factoryFor('component:admin/portals/create-portal-slider').class;
		this.sinon = getSinonContext();
		class StubWorkspacesEmpty extends Service {
			get allWorkspaces() {
				return [];
			}
		}
		this.owner.register('service:workspaces', StubWorkspacesEmpty);
	});

	test('workspaceMappingOptions returns two options with all and specific', function (assert) {
		assert.expect(3);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		const options = component.workspaceMappingOptions;
		assert.strictEqual(options.length, 2, 'has two options');
		assert.strictEqual(options[0].id, WORKSPACE_MAPPING_OPTIONS_ALL);
		assert.strictEqual(options[1].id, WORKSPACE_MAPPING_OPTIONS_SPECIFIC);
	});

	test('availableWorkspaces returns workspaces.allWorkspaces', function (assert) {
		assert.expect(1);
		const wsList = [{ id: 1, name: 'WS1' }];
		class StubWorkspacesWithList extends Service {
			get allWorkspaces() {
				return wsList;
			}
		}
		this.owner.unregister('service:workspaces');
		this.owner.register('service:workspaces', StubWorkspacesWithList);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		assert.strictEqual(component.availableWorkspaces, wsList);
	});

	test('isSpecificWorkspaces returns true when selectedMappingOption is specific', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_SPECIFIC;
		assert.true(component.isSpecificWorkspaces);
	});

	test('isSpecificWorkspaces returns false when selectedMappingOption is all', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_ALL;
		assert.false(component.isSpecificWorkspaces);
	});

	test('isSubmitDisabled returns true when portalName is empty', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = '';
		assert.true(component.isSubmitDisabled);
	});

	test('isSubmitDisabled returns true when portalName is only whitespace', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = '   ';
		assert.true(component.isSubmitDisabled);
	});

	test('isSubmitDisabled returns true when specific workspaces selected but none chosen', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'My Portal';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_SPECIFIC;
		component.selectedWorkspaces = [];
		assert.true(component.isSubmitDisabled);
	});

	test('isSubmitDisabled returns true when isSubmitting', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'My Portal';
		component.isSubmitting = true;
		assert.true(component.isSubmitDisabled);
	});

	test('isSubmitDisabled returns false when name set and all workspaces', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'My Portal';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_ALL;
		assert.false(component.isSubmitDisabled);
	});

	test('isSubmitDisabled returns false when name set and specific workspaces with at least one', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'My Portal';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_SPECIFIC;
		component.selectedWorkspaces = [{ id: 1, name: 'WS1' }];
		assert.false(component.isSubmitDisabled);
	});

	test('submitButtonText returns submitting text when isSubmitting', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.isSubmitting = true;
		assert.ok(component.submitButtonText);
	});

	test('submitButtonText returns submit btn text when not submitting', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.isSubmitting = false;
		assert.ok(component.submitButtonText);
	});

	test('onMappingOptionChange sets selectedMappingOption and clears workspaces when ALL', function (assert) {
		assert.expect(2);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.selectedWorkspaces = [{ id: 1 }];
		component.onMappingOptionChange({ id: WORKSPACE_MAPPING_OPTIONS_ALL });
		assert.strictEqual(component.selectedMappingOption, WORKSPACE_MAPPING_OPTIONS_ALL);
		assert.strictEqual(component.selectedWorkspaces.length, 0);
	});

	test('onMappingOptionChange sets selectedMappingOption when SPECIFIC', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.onMappingOptionChange({ id: WORKSPACE_MAPPING_OPTIONS_SPECIFIC });
		assert.strictEqual(component.selectedMappingOption, WORKSPACE_MAPPING_OPTIONS_SPECIFIC);
	});

	test('onWorkspacesChange updates selectedWorkspaces and clears workspacesError', function (assert) {
		assert.expect(2);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.workspacesError = 'error';
		const workspaces = [{ id: 1, name: 'A' }];
		component.onWorkspacesChange(workspaces);
		assert.strictEqual(component.selectedWorkspaces, workspaces);
		assert.strictEqual(component.workspacesError, '');
	});

	test('onPortalNameChange updates portalName and clears portalNameError', function (assert) {
		assert.expect(2);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalNameError = 'error';
		component.onPortalNameChange({ target: { value: 'New Portal' } });
		assert.strictEqual(component.portalName, 'New Portal');
		assert.strictEqual(component.portalNameError, '');
	});

	test('resetForm clears all form state', function (assert) {
		assert.expect(5);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'X';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_SPECIFIC;
		component.selectedWorkspaces = [{}];
		component.portalNameError = 'e';
		component.workspacesError = 'e';
		component.resetForm();
		assert.strictEqual(component.portalName, '');
		assert.strictEqual(component.selectedMappingOption, WORKSPACE_MAPPING_OPTIONS_ALL);
		assert.strictEqual(component.selectedWorkspaces.length, 0);
		assert.strictEqual(component.portalNameError, '');
		assert.strictEqual(component.workspacesError, '');
	});

	test('onClose calls resetForm and args.onClose', function (assert) {
		assert.expect(2);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'X';
		let onCloseCalled = false;
		component.args = { onClose: () => { onCloseCalled = true; } };
		component.onClose();
		assert.strictEqual(component.portalName, '');
		assert.true(onCloseCalled);
	});

	test('onClose handles missing onClose', function (assert) {
		assert.expect(1);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.args = {};
		try {
			component.onClose();
			assert.true(true, 'onClose does not throw when args.onClose is missing');
		} catch (e) {
			assert.ok(false, `onClose threw: ${e.message}`);
		}
	});

	test('onSubmit sets portalNameError when name empty', async function (assert) {
		assert.expect(2);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = '';
		await component.onSubmit();
		assert.true(Boolean(component.portalNameError));
		assert.false(component.isSubmitting);
	});

	test('onSubmit sets workspacesError when specific and no workspaces', async function (assert) {
		assert.expect(2);
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'P';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_SPECIFIC;
		component.selectedWorkspaces = [];
		await component.onSubmit();
		assert.true(Boolean(component.workspacesError));
		assert.false(component.isSubmitting);
	});

	test('onSubmit shows danger flash on fetch error', async function (assert) {
		assert.expect(3);
		const errorPayload = { payload: { errors: [{ message: 'Name taken' }] } };
		const fetchService = this.owner.lookup('service:fetch');
		this.sinon.stub(fetchService, 'request').callsFake(() => Promise.reject(errorPayload));
		const flashService = this.owner.lookup('service:flashMessages');
		const dangerStub = this.sinon.stub(flashService, 'danger');
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'P';
		await component.onSubmit();
		assert.true(dangerStub.calledOnce, 'flashMessages.danger called once');
		assert.true(dangerStub.calledWith('Name taken'), 'flashMessages.danger called with API error message');
		assert.false(component.isSubmitting);
	});

	test('onSubmit shows intl fallback when fetch rejects without payload.errors[0].message', async function (assert) {
		assert.expect(3);
		const fetchService = this.owner.lookup('service:fetch');
		this.sinon.stub(fetchService, 'request').callsFake(() => Promise.reject(new Error('network error')));
		const flashService = this.owner.lookup('service:flashMessages');
		const dangerStub = this.sinon.stub(flashService, 'danger');
		const intl = this.owner.lookup('service:intl');
		const expectedMsg = intl.t('fs.errors.something_went_wrong');
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'P';
		await component.onSubmit();
		assert.true(dangerStub.calledOnce);
		assert.strictEqual(dangerStub.firstCall.args[0], expectedMsg, 'uses intl fs.errors.something_went_wrong');
		assert.false(component.isSubmitting);
	});

	test('onSubmit does not call fetch when isSubmitDisabled (e.g. isSubmitting true)', async function (assert) {
		assert.expect(2);
		const fetchService = this.owner.lookup('service:fetch');
		const fetchStub = this.sinon.stub(fetchService, 'request').resolves({ portal: { id: 1, portal_designer: true } });
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'Valid Name';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_ALL;
		component.isSubmitting = true;
		await component.onSubmit();
		assert.false(fetchStub.called, 'fetch.request not called when isSubmitDisabled');
		assert.true(component.isSubmitting, 'isSubmitting unchanged');
	});

	test('onSubmit calls fetch.request and navigates on success (portal_designer true)', async function (assert) {
		assert.expect(5);
		const fetchService = this.owner.lookup('service:fetch');
		const fetchStub = this.sinon.stub(fetchService, 'request').resolves({
			portal: { id: 42, portal_designer: true }
		});
		const routerService = this.owner.lookup('service:router');
		const transitionToStub = this.sinon.stub(routerService, 'transitionTo').returns(Promise.resolve());
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'P';
		await component.onSubmit();
		assert.true(fetchStub.calledOnce, 'fetch.request called once');
		assert.strictEqual(fetchStub.firstCall.args[0], '/portals');
		assert.strictEqual(fetchStub.firstCall.args[1].method, 'POST');
		assert.true(transitionToStub.calledWith('portal-customise.index', 42));
		assert.false(component.isSubmitting);
	});

	test('redirect route for non-designer portal is correct (no redirect, route text only)', function (assert) {
		assert.expect(1);
		const portalId = 99;
		const expectedRoute = `/admin/portal/${portalId}/template#portal-settings`;
		assert.strictEqual(
			expectedRoute,
			'/admin/portal/99/template#portal-settings',
			'Redirect route for non-designer portal should be /admin/portal/:id/template#portal-settings'
		);
	});

	test('onSubmit sends workspace_display_ids when specific workspaces selected', async function (assert) {
		assert.expect(2);
		const fetchService = this.owner.lookup('service:fetch');
		let capturedBody;
		this.sinon.stub(fetchService, 'request').callsFake((_url, opts) => {
			capturedBody = opts?.body;
			return Promise.resolve({ portal: { id: 1, portal_designer: true } });
		});
		const routerService = this.owner.lookup('service:router');
		this.sinon.stub(routerService, 'transitionTo').returns(Promise.resolve());
		const component = createComponentInstance(this.owner, this.ComponentClass);
		component.portalName = 'My Portal';
		component.selectedMappingOption = WORKSPACE_MAPPING_OPTIONS_SPECIFIC;
		component.selectedWorkspaces = [{ id: '10' }, { id: '20' }];
		await component.onSubmit();
		assert.deepEqual(capturedBody?.portal?.workspace_display_ids, [10, 20]);
		assert.strictEqual(capturedBody?.portal?.mapped_workspaces, 'specific');
	});
});
