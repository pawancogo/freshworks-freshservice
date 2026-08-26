import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { AssociationsProject } from 'freshservice/tests/pages/projects/association-project-card';

import issues from 'freshservice/mirage/fixtures/freshrelease/issues';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import projects from 'freshservice/mirage/fixtures/freshrelease/projects';

import {
  generateAssociationsConfig as ticketAssociations,
  generateAssociationsPermissions as ticketAssociationPermissions
} from 'freshservice/constants/tickets/associations';

const FR_NATIVE_ACCOUNT = {
	installedApps: {
		freshrelease: { domain: 'localhost.freshrelease-dev.com' }
	},
	features: ['freshrelease']
};

const NEW_GEN_PM_ACCOUNT = {
	installedApps: {
		freshrelease: { domain: 'localhost.freshrelease-dev.com' }
	},
	features: ['fr_project']
};

async function setConfig(context, config = {}) {
  let moduleName = config?.moduleName || 'ticket';
  let type = config?.type || 'INC';
  let parentModel = config?.model || await context.store.findRecord('ticket', type === 'SR' ? 332 : 321);

  context.model = parentModel;
  context.config = getConfig({ intl: context.intl, parentModel, currentAccount: context.currentAccount, currentUser: context.currentUser, moment: context.moment, moduleName, projectService: context.projectService });
}

function getConfig({ intl, parentModel, currentAccount, currentUser, moment, moduleName, projectService }) {
  let cardConfigData = ticketAssociations({
		intl,
		parentModel,
		permissions: ticketAssociationPermissions({ parentModel, currentAccount, currentUser, projectService }),
		moment,
		currentUser,
		currentAccount,
		projectService
	});

  return {
    moduleName,
    parentModel,
    updateTabCount: () => {},
    additionalOps: {
      associatedModules: () => {}, // change list
      detachAssociatedModules: () => {}, // change list
      associatedModulesList: [],
      switchToAssociationsTab: () => {},
      cardCount: cardConfigData.filter(card => card.renderAsCard).length,
      cardConfigs: cardConfigData,
      fieldsCopyFromParent: ['priority', 'impact', 'group_id', 'category', 'department_id', 'workspace_id'],
      showDropdown: true
    }
  }
}

async function renderComponent() {
	await render(hbs`
      <ModuleItilCommon::Project
				@moduleName='ticket'
				@model={{this.ticket}}
				@config = {{this.config.additionalOps.cardConfigs}}/>`);
}

function initServices(context) {
	context.store = context.owner.lookup('service:store');
	context.moment = context.owner.lookup('service:moment');
	context.currentUser = context.owner.lookup('service:current-user');
	context.currentAccount = context.owner.lookup('service:current-account');
	context.projectService = context.owner.lookup('service:project');
	context.intl = context.owner.lookup('service:intl');
}

const currentUserService = (extendService, context) => {
	stubCurrentUser(Object.assign({}, extendService, {
		hasAbilities: (abilities) => {
			let privileges = context.owner.lookup('service:current-user').privileges;
			return privileges.some(privilege => abilities.includes(privilege));
		}
	}));
}

module('Integration | Component | module-itil-common/project', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function(){
		this.server.loadFixtures('tickets');
		this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => {
			return {
				body: { projects: [Object.assign({}, projects[0], {ownerName: 'Test User' })], meta: { total: 1, total_pages: 1, page: 1 } },
				status: 200
			}
		});

		this.server.get('/api/_/freshrelease/settings/linked_issues', () => {
			return {
				body: { issues: [Object.assign({}, issues, { projectName: projects[0].name })], meta: { total: 1, total_pages: 1, page: 1 } },
				status: 200
			}
		});

		this.ticket = await this.owner.lookup('service:store').findRecord('ticket', 321);
	})

  test('it should render associated cards', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		await renderComponent();

    assert.equal(AssociationsProject.cards.length, 2, 'should render 2 cards in this section');
  });

	test('user with work_on_projects privileges should able to see the deassociate button', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'work_on_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		await renderComponent();
		let card1 = AssociationsProject.cards[0];
    assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
  });

	test('user with manage_own_projects privileges should able to see the deassociate button', async function(assert) {
		stubCurrentAccount(FR_NATIVE_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_own_projects']
		}, this);
		// currentUserService()
		initServices(this);
		await setConfig(this);
		await renderComponent();
		let card1 = AssociationsProject.cards[0];
    assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
  });

	test('user with manage_all_projects privileges should able to see the deassociate button', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		await renderComponent();
		let card1 = AssociationsProject.cards[0];
    assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
  });

	test('user with view_projects privileges should not able to see the deassociate button', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects']
		}, this);
		initServices(this);
		await renderComponent();
		let card1 = AssociationsProject.cards[0];
    assert.false(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
  });

	test('should show the deassociate modal', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		await renderComponent();
		let card1 = AssociationsProject.cards[0];
		assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
		await card1.removeAssociationBtnClick();
		assert.true(AssociationsProject.deassociateModal.isPresent, 'should show deassociateModal pop up')
  });

	test('should able to deassociate project', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request');
		await renderComponent();
		let card1 = AssociationsProject.cards[0];
		assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
		await card1.removeAssociationBtnClick();
		assert.true(AssociationsProject.deassociateModal.isPresent, 'should show deassociateModal pop up');
		assert.equal(AssociationsProject.deassociateModal.itemLink, '/a/project_management/ws/NARSP');
		await AssociationsProject.deassociateModal.confirmBtnClick();
		// 1st api -> fetch linked project, 2nd api call -> fetch linked issues, 3rd -> deassociate api calls
		let deassociateApiCalls = spy.getCalls()[2]
		assert.equal(deassociateApiCalls.args[0], 'freshrelease/settings/unlink_fr_project');
		assert.equal(deassociateApiCalls.args[1].method, 'POST');
  });

	test('should able to deassociate project task', async function(assert) {
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request');
		await renderComponent();
		// 1st card -> project, 2nd card -> project task
		let card1 = AssociationsProject.cards[1];
		assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
		await card1.removeAssociationBtnClick();
		assert.true(AssociationsProject.deassociateModal.isPresent, 'should show deassociateModal pop up');
		assert.equal(AssociationsProject.deassociateModal.itemLink, '/a/project_management/ws/NARSP/tasks/NARSP-2');
		await AssociationsProject.deassociateModal.confirmBtnClick();
		// 1st api -> fetch linked project, 2nd api call -> fetch linked issues, 3rd -> deassociate api calls
		let deassociateApiCalls = spy.getCalls()[2]
		assert.equal(deassociateApiCalls.args[0], 'freshrelease/settings/unlink_issue');
		assert.equal(deassociateApiCalls.args[1].method, 'POST');
  });

	test('should show flash message on deassociate error response', async function(assert) {
		this.server.post('api/_/freshrelease/settings/unlink_issue', () => {
			return { error: [{ message: 'user not found' }] }
		}, 400);
		stubCurrentAccount(NEW_GEN_PM_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		let fetchService = this.owner.lookup('service:fetch');
		let sinon = getSinonContext();
		let spy = sinon.spy(fetchService, 'request');
		let failureToastrSpy = spyFlashMessage("danger");
		await renderComponent();
		// 1st card -> project, 2nd card -> project task
		let card1 = AssociationsProject.cards[1];
		assert.true(card1.isRemoveAssociationBtnPresent, 'remove association btn should be available')
		await card1.removeAssociationBtnClick();
		assert.true(AssociationsProject.deassociateModal.isPresent, 'should show deassociateModal pop up');
		assert.equal(AssociationsProject.deassociateModal.itemLink, '/a/project_management/ws/NARSP/tasks/NARSP-2');
		await AssociationsProject.deassociateModal.confirmBtnClick();
		// 1st api -> fetch linked project, 2nd api call -> fetch linked issues, 3rd -> deassociate api calls
		let deassociateApiCalls = spy.getCalls()[2]
		assert.equal(deassociateApiCalls.args[0], 'freshrelease/settings/unlink_issue');
		assert.equal(deassociateApiCalls.args[1].method, 'POST');
		// Assert
		assert.ok(
			failureToastrSpy.calledOnceWithExactly('user not found'),
			"Expected failure toastr is shown"
		);
  });

	test('should bulild the deassociation item link with freshrelease v2, for project', async function(assert) {
		stubCurrentAccount(FR_NATIVE_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		await renderComponent();
		// 1st card -> project, 2nd card -> project task
		let card1 = AssociationsProject.cards[0];
		await card1.removeAssociationBtnClick();
		assert.equal(AssociationsProject.deassociateModal.itemLink, 'http://localhost.freshrelease-dev.com/ws/NARSP');
		await AssociationsProject.deassociateModal.cancelBtnClick();
  });

	test('should bulild the deassociation item link with freshrelease v2, for project task', async function(assert) {
		stubCurrentAccount(FR_NATIVE_ACCOUNT);
		currentUserService({
			privileges: ['view_projects', 'manage_all_projects']
		}, this);
		initServices(this);
		await setConfig(this);
		await renderComponent();
		// 1st card -> project, 2nd card -> project task
		let card1 = AssociationsProject.cards[1];
		await card1.removeAssociationBtnClick();
		assert.equal(AssociationsProject.deassociateModal.itemLink, 'http://localhost.freshrelease-dev.com/ws/NARSP/tasks/NARSP-2');
		await AssociationsProject.deassociateModal.cancelBtnClick();
  });
});
