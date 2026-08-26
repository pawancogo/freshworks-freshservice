import sinon from 'sinon';
import Response from "ember-cli-mirage/response";

import { A } from '@ember/array';
import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, getContext, waitUntil, settled } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';
import { typeInSearch, clickTrigger } from 'ember-power-select/test-support/helpers';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import workspaces from 'freshservice/mirage/fixtures/workspaces/list';
import associatedProblem from 'freshservice/mirage/fixtures/problems';
import associatedChange from 'freshservice/mirage/fixtures/changes';
import associatedRelease from 'freshservice/mirage/fixtures/releases';
import requester from 'freshservice/mirage/fixtures/requesters';

import projects from 'freshservice/mirage/fixtures/freshrelease/projects';
import issues from 'freshservice/mirage/fixtures/freshrelease/issues';
import changes from 'freshservice/mirage/constants/freddy-suggestions/changes';

import Associations from 'freshservice/tests/pages/components/module-tickets/associations';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { getPaginatedDataFromArray } from 'freshservice/mirage/helpers/paginate';
import { associateChangesEndpoint } from 'freshservice/tests/integration/helpers/associations/index';

// libs
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

const TEST_ACCOUNT = {
  temp_features: [],
  features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules'],
  isFreshidV2Account: true,
  installedApps: {
    freshrelease: true
  },
  subscription: {
    subscription_plan: 'Enterprise'
  }
};

const ESM_ACCOUNT = {
  features: ['fr_project', 'form_templates', 'cmdb', 'itil_modules'],
  isFreshidV2Account: true,
  installedApps: {
    freshrelease: true
  },
  subscription: {
    subscription_plan: 'Enterprise'
  },
  isSingleWsMode: false,
  isMultiWorkspaceMode: true
};

const EMPTY_STATES = {
  po: { purchase_orders: [], meta: { total_items: 0, total_pages: 1, current_page: 1, per_page: 10 } },
  tickets: { tickets: [], requesters: [], meta: { total_items: 0, total_pages: 1, current_page: 1 } },
  problems: { problems: [], requesters: [], meta: { total_items: 0, total_pages: 1, current_page: 1 } },
  changes: { changes: [], requesters: [], meta: { total_items: 0, total_pages: 1, current_page: 1 } },
  journey_requests: { journey_requests: [], meta: { has_next: false }, users: [] },
}

const DATA = {
  project: {
    body: { projects: [projects[0]], meta: { total: 1, total_pages: 1, page: 1 } },
    status: 200
  },
  task: {
    body: { issues: [issues], meta: { total: 1, total_pages: 1, page: 1 } },
    status: 200
  }
}

const FORM_ATTACHMENT = {
	attachment_url: '',
	canonical_url: '',
	content_type: 'image/png',
	created_at: new Date(),
	id: 2,
	name: 'Image.png',
	size: 56034,
	updated_at: new Date()
}

const PLANNING_FIELDS = {
  change_reason: { description_text: 'Test Reason', description: '<p>Test Reason</p>\n', attachments: [] },
  change_impact: { description_text: 'Test Impact', description: '<p>Test Impact</p>\n', attachments: [] },
  change_plan: { description_text: 'Test Change Plan', description: '<p>Test Change Plan</p>\n', attachments: [FORM_ATTACHMENT] },
  backout_plan: { description_text: 'Test Backout plan', description: '<p>Test Backout plan</p>\n', attachments: [] },
  custom_fields: {
    invalid_field:{ description_text: 'Test Invalid', description: '<p>Test invalid</p>\n', attachments: [] }
  }
}

const FREDDY_SUGGESTIONS_TEST_ACCOUNT = {
	features: ['predictive_intelligence'],
	isFreddyCopilotEnabled: true,
	isSimilarIncidentSuggesterEnabled: true,
	hasFreddyConfig: () => true,
	isMultiWorkspaceMode: true,
}

const FREDDY_SUGGESTIONS_TEST_USER = {
	scoped_privileges: {
		0: ['initiating_change_suggester', 'edit_ticket_properties', 'view_changes'],
		1: [],
		2: [],
		3: [],
	},
};

import {
  generateAssociationsConfig as ticketAssociations,
  generateAssociationsPermissions as ticketAssociationPermissions
} from 'freshservice/constants/tickets/associations';

import {
  generateAssociationsConfig as problemAssociations,
  generateAssociationsPermissions as problemAssociationPermissions
} from 'freshservice/constants/problems/associations';

import {
  generateAssociationsConfig as changeAssociations,
  generateAssociationsPermissions as changeAssociationPermissions
} from 'freshservice/constants/changes/associations';

async function setConfig(context, config = {}) {
  let moduleName = config?.moduleName || 'ticket';
  let type = config?.type || 'INC';
  let parentModel = config?.model || await context.store.findRecord('ticket', type === 'SR' ? 332 : 321);

  context.model = parentModel;
  context.config = getConfig({
    intl: context.intl,
    parentModel,
    currentAccount: context.currentAccount,
    currentUser: config?.currentUser || context.currentUser,
    moment: context.moment,
    moduleName,
    projectService: context.projectService
  });
}

function getConfig({ intl, parentModel, currentAccount, currentUser, moment, moduleName, projectService }) {
  let cardConfigData = [];
  let associatedModulesList = [];

  function associatedModules(module) {
    if (module && !associatedModulesList.includes(module)) {
      associatedModulesList.push(module);
      associatedModulesList = Array.from(new Set(associatedModulesList));
    }
  }

  if(moduleName === 'ticket') {
    cardConfigData = ticketAssociations({
      intl,
      parentModel,
      permissions: ticketAssociationPermissions({ parentModel, currentAccount, currentUser, projectService }),
      moment,
      currentUser,
      currentAccount,
      projectService
    });
  } else if(moduleName === 'problem') {
    cardConfigData = problemAssociations({
      intl,
      parentModel,
      permissions: problemAssociationPermissions({ parentModel, currentAccount, currentUser, projectService }),
      moment,
      currentUser,
      currentAccount,
      projectService
    });
  } else if(moduleName === 'change') {
    cardConfigData = changeAssociations({
      intl,
      parentModel,
      permissions: changeAssociationPermissions({ parentModel, currentAccount, currentUser, projectService }),
      moment,
      currentUser,
      currentAccount,
      projectService
    });
  }

  return {
    moduleName,
    parentModel,
    updateTabCount: () => {},
    additionalOps: {
      associatedModules, // change list
      detachAssociatedModules: () => {}, // change list
      associatedModulesList,
      switchToAssociationsTab: () => {},
      cardCount: cardConfigData.filter(card => card.renderAsCard).length,
      cardConfigs: cardConfigData,
      fieldsCopyFromParent: ['priority', 'impact', 'group_id', 'category', 'department_id', 'workspace_id'],
      showDropdown: true
    }
  }
}

const loadTickets = (length) => {
  let context = getContext();
  let tickets = context.server.createList('ticket', 40, { type: 'Incident' });
	context.server.get('/api/_/problems/:id/tickets', (schema, request) => {
    const { filter } = request.queryParams;
    if(filter === 'list') return { tickets: A(length ? tickets.splice(0, length) : tickets) };
    return { tickets: [] };
  });
}

async function renderComponent() {
  await render(hbs`
    <UiComponents::CommonModule::Tabs::Associations
      @moduleName={{this.config.moduleName}}
      @parentModel={{this.config.parentModel}}
      @updateTabCount={{this.config.updateTabCount}}
      @additionalOps={{this.config.additionalOps}}/>`
  );
}

module('Integration | Component | ui-components/common-module/tabs/associations', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks, {
    fs: {
      modules: {
        problem: 'Problem',
        change: 'Change',
        ticket: 'Ticket',
      },
      common: {
        status: 'Status',
        priority: 'Priority'
      },
      tickets: {
        associations: {
          change_initiated_ticket: 'Change initiated by this ticket',
          change_initiating_ticket: 'Change initiating this ticket'
        }
      }
    }
  });
  setupSinonSandbox(hooks);
  setupFroalaEditor(hooks);

  hooks.beforeEach(async function(){
    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser({
      isAdmin: true,
      scoped_privileges: { 0: ['edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'edit_changes'], 1: [], 2: [], 3: [] },
      privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'view_purchase_orders', 'edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'create_changes', 'create_problems', 'work_on_projects', 'view_ci', 'manage_own_projects', 'manage_all_projects', 'view_projects'],
      language: 'en',
      userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
    });

    this.store = this.owner.lookup('service:store');
    this.store.pushPayload(workspaces);
    this.workSpaceIds = A(this.store.peekAll('workspace')).mapBy('id');
    this.moment = this.owner.lookup('service:moment');
    this.currentUser = this.owner.lookup('service:current-user');
    this.currentAccount = this.owner.lookup('service:current-account');
    this.moment.setLocale('en');
    this.marketplaceAdapter = this.owner.lookup('service:marketplaceAdapter');
    sinon.stub(this.marketplaceAdapter, 'publishEvent').returns(null);

    this.projectService = this.owner.lookup('service:project');

    this.server.loadFixtures('tickets');
    this.server.loadFixtures('changes');
    this.server.loadFixtures('problems');
    this.server.loadFixtures('users');
    this.server.loadFixtures('agents');
    this.server.loadFixtures('requesters');
  });

  hooks.afterEach(function () {
    this.owner.destroy('service:currentAccount');
  });

  hooks.after(function () {
    this.owner.destroy('service:currentUser');
  });

  test('Should render associations', async function(assert) {
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();
    assert.ok(Associations.isVisible);
  });

	test('Should render existing release associations for change', async function(assert) {
		this.server.get('/api/_/changes/:id/problems', () => (EMPTY_STATES.problems));
		this.server.get('/api/_/changes/:id/tickets', () => (EMPTY_STATES.tickets));
		this.server.get('/api/_/changes/:id/releases', () => ({
			releases: [associatedRelease[0]],
			requesters: requester,
			meta: {
				total_items: 1,
				total_pages: 1,
				current_page: 1,
			},
		}));

    await setConfig(this, {moduleName: 'change'});
    await renderComponent();

    const associatedReleaseCard = Associations.currentlyAssociated.cards.objectAt(0);
    assert.equal(associatedReleaseCard.statusText, associatedRelease[0].status_name, 'Associated release status name is shown');
  });

  test('Should render associations empty state and show association dropdown with 5 items', async function (assert) {
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();
    assert.ok(Associations.emptyStateVisible);
    assert.ok(Associations.dropdown.isVisible);
    await Associations.dropdown.open();
    assert.equal(Associations.dropdown.itemsCount, 5);
  });

  test('Should not render certain dropdown options when business agent restriction feature is enabled', async function (assert) {
    stubCurrentAccount(TEST_ACCOUNT);

    let workspace = await this.server.create('workspace', { business_workspace: true });
    await this.store.pushPayload({ workspaces: [workspace]});
    let parentModel = await this.server.create('ticket', { workspace_id: workspace.id, type: 'Incident' });

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this, {
      model: await this.store.findRecord('ticket', parentModel.id)
    });
    await renderComponent();
    await Associations.dropdown.open();
    assert.equal(Associations.dropdown.itemsCount, 2);
  });

  test('Should render associations with data', async function(assert) {
    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();

    // problem is associated at index 0 and change is associated at index 1 and 2
    const associatedProblemCard = Associations.currentlyAssociated.cards.objectAt(0);
    const associatedChangeCard = Associations.currentlyAssociated.cards.objectAt(1);

    // problem association value checks
    assert.equal(associatedProblemCard.statusText, associatedProblem[0].status_name, 'Associated problem status name is shown');
    assert.equal(associatedProblemCard.priorityText, associatedProblem[0].priority_name, 'Associated problem priority name is shown');

    // change association value checks
    assert.equal(associatedChangeCard.statusText, associatedChange[0].status_name, 'Associated change status name is shown');
    assert.equal(associatedChangeCard.priorityText, associatedChange[0].priority_name, 'Associated change priority name is shown');

    assert.equal(Associations.currentlyAssociated.cardCount, 5, 'All associated cards shown correctly');
  });

  test('Should remove associated problem', async function(assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();

    assert.ok(Associations.currentlyAssociated.cards.objectAt(0).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();
    assert.ok(successFlash.calledOnce);
  });

  test('Should throw 500 when we try to remove associated problem', async function (assert) {
    let failureToastrSpy = spyFlashMessage('danger');

    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));
    this.server.put('/api/_/tickets/:id/problems/:id', {}, 500);

    await setConfig(this);
    await renderComponent();

    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    await Associations.currentlyAssociated.detach();
    assert.ok(
      failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
      'Failure toastr message is displayed as expected'
    );
  });

  test('Should remove associated change', async function(assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();

    assert.ok(Associations.currentlyAssociated.cards.objectAt(1).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(1).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();
    assert.ok(successFlash.calledOnce);
  });

  test('Should remove associated change cause', async function(assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();

    assert.ok(Associations.currentlyAssociated.cards.objectAt(2).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(2).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();
    assert.ok(successFlash.calledOnce);
  });

  test('Should remove associated project', async function(assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();

    assert.ok(Associations.currentlyAssociated.cards.objectAt(3).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(3).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();
    assert.ok(successFlash.calledOnce);
  });

  test('Should remove associated project task', async function(assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();

    assert.ok(Associations.currentlyAssociated.cards.objectAt(4).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(4).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();
    assert.ok(successFlash.calledOnce);
  });

  test('Should associate problem via new form', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    assert.ok(Associations.modals.problemModalVisible);
    await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
    await Associations.createEntityAndLink();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should associate change via new form', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.createList('change-template', 40);
    this.server.get('/api/_/change-templates', (schema) => ({
      change_templates: schema.db.changeTemplates
    }));
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);
    await Associations.modals.close();
    assert.notOk(Associations.modals.changeModalVisible);
    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);
    await clickTrigger('.template-list-dropdown');
    await typeInSearch('.template-list-dropdown', 'S');
    await typeInSearch('.template-list-dropdown', 'Sample');
    await selectChoose('.template-list-dropdown .ember-power-select-trigger', '.ember-power-select-option', 1);
    await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
    await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"));
    await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));
    await Associations.createEntityAndLink();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should throw blackout window warning while trying to create a change via association modal', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.post('/api/_/change_windows/matching_windows', () => {
      return {
        blackout_found: true,
        blackout_window: {
            name: "blackoutwindow",
            id: 1
        }
      };
    });

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);

    await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
    await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"));
    await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));
    await Associations.createEntityAndLink();
    assert.ok(Associations.modals.blackoutWindowWarnPopUpVisible, 'Black out window warning pop up is visible');
    await Associations.confirmationPopUpCancel();
    assert.notOk(Associations.modals.blackoutWindowWarnPopUpVisible, 'Black out window warning pop up is not visible once cancelled');
    await Associations.createEntityAndLink();
    await Associations.confirmationPopUpSubmit();

    assert.ok(successFlash.calledOnce, 'Change created successfully from blackout window confirmation pop up');
  });

  test('Should show planning fields in form while associating change via new form', async function (assert) {
    let successFlash = spyFlashMessage('success');
    this.server.create('change-template', {
      template_data: {
        subject: 'Template with planning fields',
        change_type: 1,
        planning_fields: PLANNING_FIELDS
      }
    });

    this.server.get('/api/_/change-templates/:id', (schema, request) => {
      return { change_template: schema.db.changeTemplates.find(request.params.id) };
    });

    this.server.get('/api/_/change-templates', () => {
      return {
        change_templates: [{ id: 1, name: "Template", type: "shared", workspace_id: 2 }],
        meta: { max_template_count: 1 }
      }
    });

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);

    await clickTrigger('.template-list-dropdown');
    await selectChoose('.template-list-dropdown .ember-power-select-trigger', '.ember-power-select-option', 0);
    await settled();

    const assertPlanningFields = (planningFieldsData, prefix = '') => {
      let fieldName, planningFieldHash;
      for ([fieldName, planningFieldHash] of Object.entries(planningFieldsData)) {
        if (fieldName === 'custom_fields') continue;
        let selector = `[data-test-id=${prefix}${fieldName}]`;
        assert.dom(`${selector} .froala-editor-container .fr-element`).hasText(planningFieldHash.description_text, `${fieldName} planning field has value set`);
      }
    };

    assertPlanningFields(PLANNING_FIELDS);

    await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
    await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"));
    await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));
    await Associations.createEntityAndLink();
    assert.ok(successFlash.calledOnce);
  });

  test('Should throw 500 when we associate change via new form', async function (assert) {
    this.server.fieldsConfig = { renderCustomFields: true };

    stubCurrentAccount(ESM_ACCOUNT);
    stubCurrentUser({
      isAdmin: true,
      scoped_privileges: { 0: ['edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'create_changes'], 1: [], 2: [], 3: [] },
      privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'view_purchase_orders', 'edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'create_changes', 'create_problems', 'work_on_projects', 'view_ci', 'manage_own_projects', 'manage_all_projects', 'view_projects'],
      language: 'en',
      userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
    });

    let failureToastrSpy = spyFlashMessage('danger');

    this.server.createList('change-template', 40);
    this.server.get('/api/_/change-templates', (schema) => {
      let templates = schema.db.changeTemplates;
      templates.forEach(template => {
        template.workspace_id = this.workSpaceIds[0];
      });
      return { change_templates: templates }
    });
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.put('/api/_/tickets/:id/changes/:id', {
      errors: [{
        code: 'invalid_value'
      }]
    }, 500);


    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await clickTrigger('.template-list-dropdown');
    await typeInSearch('.template-list-dropdown', 'Sample');
    await FormFields.selectSingle('workspaceId', '0');
		await FormFields.selectSingle('changeType', '1');
    await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
    await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"));
    await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));
    await Associations.fillCfTextField('Custom text');
    await Associations.fillCfParaField('Custom para');
		await FormFields.selectSingle('priority', '1');
    await Associations.toggleCfCheckboxField();
    await Associations.createEntityAndLink();

    assert.ok(failureToastrSpy.calledOnce);
  });

  test('Should associate project via new form', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(3).openAssociationModalForEntity();
    assert.ok(Associations.modals.projectModalVisible);
    await Associations.createProjectAndLink();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should associate task via new form', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(4).openAssociationModalForEntity();
    assert.ok(Associations.modals.projectTaskModalVisible);
    await FormFields.selectSingle('projectId', '0');
    await FormFields.selectSingle('issueTypeId', '0');
    await FormFields.autocompleteSelectMultiple('reporterId', 'Rajesh', '0');
    await Associations.createProjectAndLink();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should associate existing problem', async function (assert) {
    stubCurrentAccount({
      temp_features: [],
      features: ['form_templates', 'cmdb', 'itil_modules']
    })
    this.server.get('/api/_/tickets/:id/problems', (schema, request) => {
      const { filter } = request.queryParams;
      if(filter === 'list') return { problems: A(schema.db.problems) };
      return { problems: []}
    });
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    assert.ok(Associations.modals.problemModalVisible);
    await Associations.changeToExistingEntitiesSection();
    await Associations.searchInput('email');
    await Associations.selectFirstResult();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 1);

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    let disabled = Associations.dropdown.entities.objectAt(0).classNames.includes('disabled');
    assert.ok(disabled, 'Problem associate button is disabled after we associated');
  });

  test('Should associate existing change', async function (assert) {
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));

    this.server.get('/api/_/tickets/:id/changes', (schema, request) => {
      const { filter } = request.queryParams;
      if(filter === 'list') return { changes: A(schema.db.changes) };
      return { changes: []}
    });

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);
    await Associations.changeToExistingEntitiesSection();
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.selectedCheckboxCount, 1);
  });

  test('Should associate existing change cause', async function (assert) {
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));

    this.server.get('/api/_/tickets/:id/changes', (schema, request) => {
      const { filter } = request.queryParams;
      if(filter === 'list') return { changes: A(schema.db.changes) };
      return { changes: []}
    });

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(2).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.selectedCheckboxCount, 1);
  });

  test('Should associate existing project', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(3).openAssociationModalForEntity();
    assert.ok(Associations.modals.projectModalVisible);
    await Associations.changeToExistingEntitiesSection();
    await Associations.selectFirstResult();
    await Associations.linkExistingEntity();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should associate existing task', async function (assert) {
    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));

    await setConfig(this);
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(4).openAssociationModalForEntity();
    assert.ok(Associations.modals.projectTaskModalVisible);
    await Associations.changeToExistingEntitiesSection();
    await selectChoose('#projectDropdownList', '.ember-power-select-option', 1);
    await Associations.selectFirstResult();
    await Associations.linkExistingEntity();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should render associated entities', async function (assert) {
    this.store.unloadAll('purchase-order');
    this.server.createList('purchase-order', 15);

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.get('/api/_/tickets/:id/purchase-orders', (schema, request) => {
      const params = request.queryParams;

      const limit = 10;
      const offset = +params.offset || 0;
      const maxIndex = offset + limit;

      const allPO = schema.db.purchaseOrders;
      // if offset is 0, get first 10
      const po = allPO.slice(offset, maxIndex);
      // to check if next set of elements exist, start with previous max & twice of previous max
      const hasNext = allPO.slice(maxIndex, maxIndex * 2).length > 0;

      return {
        purchase_orders: po,
        meta: { has_next: hasNext }
      }
    });

    await setConfig(this, { type: 'SR' });
    await renderComponent();
    await Associations.viewMoreAssociations();
    assert.equal(Associations.currentlyAssociated.cardCount, 16);
  });

  test('Should render associations empty state and show association dropdown with 5 items for SR', async function (assert) {
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.get('/api/_/tickets/:id/purchase-orders', () => (EMPTY_STATES.po));

    await setConfig(this, { type: 'SR' });
    await renderComponent();
    assert.ok(Associations.emptyStateVisible);
    assert.ok(Associations.dropdown.isVisible);
    await Associations.dropdown.open();
    assert.equal(Associations.dropdown.itemsCount, 5);
  });

  // L2 - https://freshworks.freshrelease.com/ws/FS/tasks/FS-125265
  test('Should render dropdown without problem for SR even if permission is present', async function (assert) {
    stubCurrentUser({
      isAdmin: true,
      scoped_privileges: { 0: ['edit_ticket_properties', 'view_changes', 'view_problems'], 1: [], 2: [], 3: [] },
      privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'edit_ticket_properties', 'view_changes', 'view_problems', 'create_changes'],
      language: 'en'
    });

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.get('/api/_/tickets/:id/purchase-orders', () => (EMPTY_STATES.po));

    await setConfig(this, { type: 'SR', currentUser: this.owner.lookup('service:current-user') });
    await renderComponent();
    assert.ok(Associations.emptyStateVisible);
    assert.ok(Associations.dropdown.isVisible);
    await Associations.dropdown.open();
    assert.equal(Associations.dropdown.itemsCount, 1);
    assert.equal(Associations.dropdown.entities.objectAt(0).text, 't:fs.common.modules.associations.change_initiated_ticket:()');
  });

  test('Should associate multiple existing purchase order', async function (assert) {
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.get('/api/_/tickets/:id/purchase-orders', () => (EMPTY_STATES.po));

    await setConfig(this, { type: 'SR' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    assert.ok(Associations.modals.poModalVisible);
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.associateCheckBoxes.objectAt(1).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 2);
  });

  test('Should associate existing tickets in problem module', async function (assert) {
    loadTickets();
    this.server.get('/api/_/problems/:id/changes', () => ({ changes: [] }));

    let successFlash = spyFlashMessage('success');

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.associateCheckBoxes.objectAt(1).select();
    await Associations.linkExistingEntity();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 2);
  });

  test('Should associate all existing tickets in problem module', async function (assert) {
    loadTickets(5);
    this.server.get('/api/_/problems/:id/changes', () => ({ changes: [] }));

    let successFlash = spyFlashMessage('success');

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await Associations.selectAll();
    await Associations.linkExistingEntity();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 5);
  });

  test('Should associate all existing tickets & disable after selecting 30 tickets in problem module', async function (assert) {
    this.server.get('/api/_/problems/:id/changes', () => ({ changes: [] }));

    loadTickets();

    let successFlash = spyFlashMessage('success');

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    // select
    await Associations.associateCheckBoxes.objectAt(0).select();
    assert.ok(Associations.associateCheckBoxes.objectAt(0).selected);
    // de-select
    await Associations.associateCheckBoxes.objectAt(0).select();
    assert.notOk(Associations.associateCheckBoxes.objectAt(0).selected);
    await Associations.selectAll();
    assert.ok(Associations.associateCheckBoxes.objectAt(30).disabled, 'Rest of the checkboxes should be disabled');
    await Associations.associateCheckBoxes.objectAt(0).select();
    assert.notOk(Associations.associateCheckBoxes.objectAt(30).disabled, '31st checkbox should be enabled if selection goes less than 30');
    await Associations.associateCheckBoxes.objectAt(0).select();
    assert.ok(Associations.associateCheckBoxes.objectAt(30).disabled, '31st checkbox should be disabled if selection goes equal to 30');
    await Associations.linkExistingEntity();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 30);
  });

  test('Should search for tickets in existing tickets in problem module', async function (assert) {
    loadTickets();

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();

    assert.ok(Associations.isSelectAllVisible, 'Select All checkbox is visible');
    await Associations.selectAll();

    assert.ok(Associations.associateCheckBoxes.objectAt(30).disabled, 'Rest of the checkboxes should be disabled');
    await Associations.searchInput('Random');
    await Associations.searchInputTrigger('Random');
    assert.ok(Associations.emptyStateInModalVisible);
  });

  test('Should search & associate tickets in the existing tickets list in problem module', async function (assert) {
    loadTickets();

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await Associations.searchInput('I');
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 9);

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await Associations.searchInput('Issue');
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 10);
  });

  test('Should throw a 500 error for the search API of tickets in the problem module', async function (assert) {
    this.server.get('/api/_/problems/tickets/search', () => {
      return new Response(500, {}, {
        description: "Invalid Value",
        errors: [{ message: "Invalid value", code: "invalid_field" }]
      });
    });
    loadTickets();

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await Associations.searchInput('Issue');

    assert.ok(Associations.emptyStateInModalVisible);
  });

	skip('Should retain the selected items IDs when user searches for a ticket in problem module', async function (assert)  {
		loadTickets();
		await setConfig(this, { moduleName: 'problem' });
		await renderComponent();
		await Associations.dropdown.open();
		await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
		assert.equal(Associations.selectedChipSetCount, 0);

		// Select first 10 items and check if the chips are shown.
		for (let i = 0; i < 10; i++)
			await Associations.associateCheckBoxes.objectAt(i).select();
		assert.equal(Associations.selectedChipSetCount, 10);
		assert.notOk(Associations.expandChipSetVisible, 'Show more button should not be rendered');

		// Select first 10 items and check if the chips are shown.
		for (let i = 10; i < 15; i++)
			await Associations.associateCheckBoxes.objectAt(i).select();

		// Check if the selected IDs are updated
		assert.equal(Associations.selectedChipSetCount, 10);
		assert.ok(Associations.expandChipSetVisible, 'Show more button should be rendered');
		assert.equal(Associations.moreChipSetListText, this.intl.t('fs.common.modules.associations.remaining_count', { count: 5 }), 'match the text');

		// Filter results based on input
		await Associations.searchInput('Keyboard');
		// Check the selected IDs are still avialable after the filtering
		assert.equal(Associations.selectedChipSetCount, 10);

		let count = 5;

		for (let i = 0; i < 4; i++) {
			if (!Associations.associateCheckBoxes.objectAt(i).selected){
				// Select new items, without unselecting the previously selected itesm
				await Associations.associateCheckBoxes.objectAt(i).select();
				count += 1;
			}
		}

		// Check if the selected IDs are updated
		assert.equal(Associations.moreChipSetListText, this.intl.t('fs.common.modules.associations.remaining_count', { count }), 'match the text');

		// Clear search input and check if the previously selected IDs are still preserved.
		await Associations.searchInput('');
		await Associations.expandChipSetList();
		// check if the selected IDs are still preserved
		assert.equal(Associations.selectedChipSetCount, 10 + count);
	});

  // Informed respective dev, skipping it for now
  skip('Should load more existing tickets via infinity scroll', async function (assert) {
    this.server.createList('ticket', 60, { type: 'Incident' });

    this.server.get('api/_/problems/:id/tickets', (schema, request) => {
      let params = request.queryParams;

      if (params.filter === 'list') {
        let tickets = schema.db.tickets;
        let perPage = 30;
        let page = params.page || 1;
        let has_next = false;

        let paginated = getPaginatedDataFromArray(tickets, perPage, page);
        has_next = paginated.has_next;

        return {
          tickets: paginated.data,
          meta: {
            has_next
          }
        }
      }

      return { tickets: [] };
    });

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();
    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    await Associations.scrollInfinityLoaderInView();

    await waitUntil(() => {
      return Associations.associateCheckBoxes.length === 2 * 30;
    }, { timeout: 2000 });

    assert.equal(Associations.associateCheckBoxes.length , 2 * 30, 'Tickets are lazy loaded');
  });

  test('Should able to associate existing both ticket and problem in the change module', async function (assert) {
    loadTickets();

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    assert.ok(Associations.isSelectAllVisible, 'Select All checkbox is hidden');
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 1);

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(1).openAssociationModalForEntity();
    assert.ok(Associations.isSelectAllVisible, 'Select All checkbox is hidden');
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 2);


    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(2).openAssociationModalForEntity();
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 3);

    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    await Associations.currentlyAssociated.detach();
    assert.equal(Associations.currentlyAssociated.cardCount, 2);

    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    await Associations.currentlyAssociated.detach();
    assert.equal(Associations.currentlyAssociated.cardCount, 1);

    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    await Associations.currentlyAssociated.detach();
    assert.equal(Associations.currentlyAssociated.cardCount, 0);
  });

  test('Should able to associate new release in the change module', async function (assert) {
    stubCurrentUser({
      isAdmin: true,
      scoped_privileges: { 0: ['edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'edit_changes', 'view_releases', 'edit_releases', 'create_releases', 'manage_releases'], 1: [], 2: [], 3: [] },
      privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'view_purchase_orders', 'edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'create_changes', 'create_problems', 'work_on_projects', 'view_ci', 'manage_own_projects', 'manage_all_projects', 'view_projects', 'view_releases', 'edit_releases', 'create_releases', 'manage_releases'],
      language: 'en',
      userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
    })
    this.currentUser = this.owner.lookup('service:current-user');

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    await Associations.copyFromParent();
    await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"));
    await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));
    await Associations.createEntityAndLink();
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should able to associate existing release in the change module', async function (assert) {
    this.server.createList('release', 5);

    stubCurrentUser({
      isAdmin: true,
      scoped_privileges: { 0: ['edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'edit_changes', 'view_releases', 'edit_releases', 'create_releases', 'manage_releases'], 1: [], 2: [], 3: [] },
      privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'view_purchase_orders', 'edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'create_changes', 'create_problems', 'work_on_projects', 'view_ci', 'manage_own_projects', 'manage_all_projects', 'view_projects', 'view_releases', 'edit_releases', 'create_releases', 'manage_releases'],
      language: 'en',
      userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
    })
    this.currentUser = this.owner.lookup('service:current-user');

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    await Associations.changeToExistingEntitiesSection();
    await Associations.selectFirstResult();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should able to associate & remove existing project & project task in the change module', async function (assert) {
    loadTickets();

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(3).openAssociationModalForEntity();
    assert.ok(Associations.modals.projectModalVisible);
    await Associations.changeToExistingEntitiesSection();
    await Associations.selectFirstResult();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 1);

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(4).openAssociationModalForEntity();
    assert.ok(Associations.modals.projectTaskModalVisible);
    await Associations.changeToExistingEntitiesSection();
    await selectChoose('#projectDropdownList', '.ember-power-select-option', 1);
    await Associations.selectFirstResult();
    await Associations.linkExistingEntity();
    assert.equal(Associations.currentlyAssociated.cardCount, 2);

    assert.ok(Associations.currentlyAssociated.cards.objectAt(0).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();

    assert.ok(Associations.currentlyAssociated.cards.objectAt(0).hasDetachItem);
    await Associations.currentlyAssociated.cards.objectAt(0).detachItem();
    assert.ok(Associations.currentlyAssociated.detachModalVisible);
    await Associations.currentlyAssociated.detach();
  });

  test('Should show selectAll checkbox in the change module', async function (assert) {
    this.server.put('/api/_/changes/:id/tickets/associate', (schema, request) => {

      const { item_ids, module_type } = JSON.parse(request.requestBody);
      this.moduleType = module_type;
      const associatedTicket = schema.db.tickets.filter(ticket => item_ids.includes(+ticket.id));
      const requester = schema.db.requesters.filter(req => +req.id === associatedTicket[0].requester_id);

      return {
        requesters: requester,
        tickets: associatedTicket
      }
    });

    stubCurrentAccount({
      features: ['form_templates', 'cmdb', 'itil_modules']
    })
    this.currentAccount = this.owner.lookup('service:current-account');
    loadTickets();

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    assert.ok(Associations.isSelectAllVisible, 'Select All checkbox is visible');
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();

    assert.equal(this.moduleType, 'ticket', 'Request payload is sent as expected');
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should throw error 500 when we try to associate ticket in the change module', async function (assert) {
    this.server.put('/api/_/changes/:id/tickets/associate', {
      errors: [{
        code: 'invalid_value'
      }]
    }, 500);
    let failureToastrSpy = spyFlashMessage('danger');

    loadTickets();

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();

    assert.ok(failureToastrSpy.calledOnce);
  });

  test('Should throw error 500 when we try to fetch existing problem in the change module', async function (assert) {
    this.server.get('/api/_/changes/:id/problems', {}, 500);
    let failureToastrSpy = spyFlashMessage('danger');

    loadTickets();

    await setConfig(this, { moduleName: 'change' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(2).openAssociationModalForEntity();

    assert.ok(
      failureToastrSpy.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')),
      'Failure toastr message is displayed as expected'
    );

    await Associations.cancelExistingSideModal();
  });

  test('Should associate change via new form for problem module and perform copy from parent', async function (assert) {
    this.server.fieldsConfig = { renderCustomFields: true };

    stubCurrentAccount(ESM_ACCOUNT);
    stubCurrentUser({
      isAdmin: true,
      scoped_privileges: { 0: ['edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'work_on_projects', 'manage_own_projects', 'manage_all_projects', 'create_changes'], 1: [], 2: [], 3: [] },
      privileges: ['manage_tickets', 'manage_problems', 'manage_changes', 'view_purchase_orders', 'edit_ticket_properties', 'view_changes', 'view_problems', 'create_and_edit_purchase_orders', 'create_changes', 'create_problems', 'work_on_projects', 'view_ci', 'manage_own_projects', 'manage_all_projects', 'view_projects'],
      language: 'en',
      userData: { privileged_workspaces: { create_changes: [1, 8, 11, 9] } }
    });

    let successFlash = spyFlashMessage('success');

    this.server.get('/api/_/problems/:id/tickets', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/problems/:id/changes', () => (EMPTY_STATES.changes));
    this.server.createList('change-template', 10);
    this.server.get('/api/_/change-templates', (schema) => {
      let templates = schema.db.changeTemplates;
      templates.forEach(template => {
        template.workspace_id = this.workSpaceIds[0];
      });
      return { change_templates: templates }
    });

    await setConfig(this, { moduleName: 'problem' });
    await renderComponent();

    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(0).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);
    await Associations.copyFromParent();
    await FormFields.autocompleteSelectMultiple('requesterId', 'Support', '0');
    await FormFields.selectSingle('workspaceId', '0');
		await FormFields.selectSingle('changeType', '1');
    await FormFields.calendarSelectSingleDate("plannedStartDate", this.moment.moment(new Date()).format("YYYY-MM-DD"));
    await FormFields.calendarSelectSingleDate("plannedEndDate", this.moment.moment(new Date()).add(1, "days").format("YYYY-MM-DD"));

    await Associations.fillCfTextField('Custom text');
    await Associations.fillCfParaField('Custom para');
    await Associations.toggleCfCheckboxField();

    await Associations.createEntityAndLink();
    assert.ok(successFlash.calledOnce);
    assert.equal(Associations.currentlyAssociated.cardCount, 1);
  });

  test('Should render project and project task card for freshrelease native(V2) integrations', async function(assert) {
    stubCurrentAccount({
      installedApps: {
        freshrelease: { domain: 'localhost.freshrelease-dev.com' }
      },
      features: ['freshrelease']
    })
    this.server.get('/api/_/freshrelease/settings/fetch_linked_fr_projects', () => (DATA.project));
    this.server.get('/api/_/freshrelease/settings/linked_issues', () => (DATA.task));

    await setConfig(this);
    await renderComponent();
    assert.equal(Associations.currentlyAssociated.cardCount, 5);
  });

  test('Should render Freddy suggestions, associate/de-associate a change, and add/remove it from the suggestions list', async function(assert) {
    stubCurrentAccount(FREDDY_SUGGESTIONS_TEST_ACCOUNT);
    stubCurrentUser(FREDDY_SUGGESTIONS_TEST_USER);

    associateChangesEndpoint.call(this);
    await this.store.findAll('workspace');
	  let workspace = this.store.peekRecord('workspace', 8);
    await setConfig(this);
    this.config.parentModel.setProperties({
      workspaceId: workspace.id,
      assocChangeCausesIds: []
    });
    const changeIds = changes[this.config.parentModel.id].initiating_changes.closed;
	  changeIds.forEach((id) => this.server.create(
      'change',
      {
        id,
        workspace_id: workspace.id,
      },
      'withRequester'
    ));
    await renderComponent();

    let cardItemTitle = Associations.freddySuggestions.initiatingChanges.objectAt(0).info.subject.text;
    assert.equal(Associations.currentlyAssociated.cardCount, 3);
    await Associations.dropdown.open();
    await Associations.dropdown.entities.objectAt(2).openAssociationModalForEntity();
    assert.ok(Associations.modals.changeModalVisible);
    await Associations.associateCheckBoxes.objectAt(0).select();
    await Associations.linkExistingEntity();
    assert.notEqual(cardItemTitle, Associations.freddySuggestions.initiatingChanges.objectAt(0).info.subject.text, 'Item removed from freddy suggestions');
    assert.equal(Associations.currentlyAssociated.cardCount, 4, 'Item is associated');

    cardItemTitle = Associations.freddySuggestions.initiatingChanges.objectAt(0).info.subject.text;
    await Associations.currentlyAssociated.cards.objectAt(3).detachItem();
    await Associations.currentlyAssociated.detach();
    assert.equal(Associations.freddySuggestions.initiatingChanges.length, 2, 'Item added to freddy suggestions');
    assert.equal(Associations.currentlyAssociated.cardCount, 2, 'Item is deassociated');
  });

  test('Should not render journey request card section if no journey requests are associated', async function(assert) {
    assert.expect(2);
    this.currentAccount.journeysEnabled = true;

    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.get('/api/_/tickets/:id/journey-requests', () => (EMPTY_STATES.journey_requests));

    await setConfig(this);
    await renderComponent();
    assert.equal(Associations.currentlyAssociated.cardCount, 0, 'Journey request card is not rendered if no journey requests are associated');
    assert.ok(Associations.emptyStateVisible, 'Empty state is rendered if no journey requests are associated');
  });

  test('Should render automatically associated journey request card when JR association is present', async function(assert) {
    assert.expect(5);
    this.currentAccount.journeysEnabled = true;
    
    const journeyRequest = await this.server.create('journey_request');
    await this.store.pushPayload({ journeyRequest: journeyRequest});
    const journeyRequestRecord = this.store.peekRecord('journey-request', journeyRequest.id);
    this.server.get('/api/_/tickets/:id/problems', () => (EMPTY_STATES.problems));
    this.server.get('/api/_/tickets/:id/changes', () => (EMPTY_STATES.changes));
    this.server.get('/api/_/tickets/:id/journey-requests', () => ({
      journey_requests: [journeyRequest],
      meta: { has_next: false }
    }));

    await setConfig(this);
    await renderComponent();
    assert.equal(Associations.currentlyAssociated.cardCount, 1, 'Journey request card is rendered');
    assert.equal(Associations.currentlyAssociated.cards.objectAt(0).itemLabel, journeyRequest.title, 'Journey request card title is rendered correctly');
    assert.equal(Associations.currentlyAssociated.cards.objectAt(0).statusText, journeyRequestRecord.statusText, 'Journey request card status is rendered correctly');
    assert.equal(Associations.currentlyAssociated.cards.objectAt(0).itemLink, `/a/journeys/requests/${journeyRequestRecord.displayId}`, 'Journey request card link is rendered correctly');
    assert.notOk(Associations.currentlyAssociated.cards.objectAt(0).hasDetachItem, 'Journey request card does not have detach item');
  });
});
