import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Departments from 'freshservice/tests/pages/components/module-clients/departments';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

module('Integration | Component | module-clients | details | departments | department-details', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.departmentFormService = this.owner.lookup('service:msp.department-form');
    stubRouter();
	});

  async function renderComponent() {
    return render(hbs`
     <ModuleClients::Details::Departments::DepartmentDetails
        @sendActivationMail={{this.sendActivationConfig}}
        @departmentId={{this.departmentId}}
        @clientId={{2}}
        @backCallback={{this.backCallback}}
      />`
    );
  }

  test('MSP_ENV: it renders', async function(assert) {
    assert.expect(2);
    this.server.loadFixtures('departments');
    this.setProperties({
      departmentId: 9085,
      backCallback: sinon.spy()
    })
    await render(hbs`
     <ModuleClients::Details::Departments::DepartmentDetails
        @sendActivationMail={{this.sendActivationConfig}}
        @departmentId={{this.departmentId}}
        @clientId={{2}}
        @backCallback={{this.backCallback}}
      />`
    );

    this.server.get(`/api/_/ws/2/departments/${this.departmentId}`, (schema, request) => {
      assert.equal(request.url, '/api/_/ws/2/departments/1', `get department details for department with ${this.departmentId} called`);
      let department = this.store.peekAll('department').firstObject
			return { department };
		});
  
    assert.dom('.department-details-container').exists('')
		 .hasTagName('div');
  });

	test('MSP_ENV: it should redirect to department list if record not found', async function (assert) {
    assert.expect(3);
		this.server.loadFixtures('departments');
    const errorFlash = spyFlashMessage('danger');
    this.setProperties({
      departmentId: 9085,
      backCallback: sinon.spy(),
    })
		this.server.get(`/api/_/departments/${this.departmentId}`, () => {}, 404);
    await render(hbs`
     <ModuleClients::Details::Departments::DepartmentDetails
        @sendActivationMail={{this.sendActivationConfig}}
        @departmentId={{this.departmentId}}
        @clientId={{2}}
        @backCallback={{this.backCallback}}
      />`
    );
		assert.ok(errorFlash.calledWithExactly(this.intl.t('fs.errors.generic_error')), 'Toast message is shown for record not found scenario');
    assert.deepEqual(this.router.transitionTo.args[0][0].queryParams, { selected_item: null }, 'selected_item query param is set to null which will display department list');
    this.server.get(`/api/_/departments/${this.departmentId}`, () => {}, 500);
    await render(hbs`
     <ModuleClients::Details::Departments::DepartmentDetails
        @sendActivationMail={{this.sendActivationConfig}}
        @departmentId={{this.departmentId}}
        @clientId={{2}}
        @backCallback={{this.backCallback}}
      />`
    );
		assert.ok(errorFlash.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Toast message is shown for something went wrong scenario');
});

  test('MSP_ENV: should render associated members', async function (assert) {
    assert.expect(3);
    this.server.loadFixtures('departments');
    const errorFlash = spyFlashMessage('danger');
    this.setProperties({
      departmentId: 9085,
      backCallback: sinon.spy()
    })
    this.server.get(`/itil/departments/${this.departmentId}/department_users`, {}, 400);
    await renderComponent();
    assert.ok(errorFlash.calledOnce, 'error flash called for department users api');
    this.server.get(`/itil/departments/${this.departmentId}/department_users`, () => {
      return {
        success: true,
        users: [{ user: { name: 'Jack', email: 'jacksprrow@gmail.com' } }]
      }
    }, 200);
  
    await renderComponent();
    assert.ok(Departments.memberAssociationContainerPresent, 'member association container present');
    assert.equal(Departments.associatedMembers.length, 1, 'listing associated members')
  });

  skip('MSP_ENV: should add members to deparment', async function (assert) {
    assert.expect(3);
    this.server.loadFixtures('departments');
    const errorFlash = spyFlashMessage('danger');
    this.setProperties({
      departmentId: 9085,
      backCallback: sinon.spy()
    })
    this.server.get(`/itil/departments/${this.departmentId}/department_users`, () => {
      return {
        success: true,
        users: [{ user: { name: 'Jack', email: 'jacksprrow@gmail.com' } }]
      }
    }, 200);

    await renderComponent();
    this.server.post(`/itil/departments/${this.departmentId}/add_member`, () => {}, 400);
    await FormUtils.autocompleteSelectMultipleByText('member', 'support', 'Support Team');
    assert.ok(errorFlash.calledOnce, 'error flash message displayed for add member');
    this.server.post(`/itil/departments/${this.departmentId}/add_member`, () => {
      assert.ok('add member apicalled');
      return {};
    }, 200);
    await FormUtils.autocompleteSelectMultipleByText('member', 'support', 'Support Team');
    await FormUtils.autocompleteSelectMultipleByText('member', 'support', 'Support Team');
    assert.equal(Departments.associatedMembers.length, 2, 'Added member to the department');
  });

  skip('MSP_ENV: should remove members to deparment', async function (assert) {
    assert.expect(4);
    this.server.loadFixtures('departments');
    const errorFlash = spyFlashMessage('danger');
    this.setProperties({
      departmentId: 9085,
      backCallback: sinon.spy()
    })
    this.server.get(`/itil/departments/${this.departmentId}/department_users`, () => {
      return {
        success: true,
        users: [
          { user: { name: 'Jack', email: 'jacksprrow@gmail.com', id: 1001 } },
          { user: { name: 'Arya', email: 'aryastark@gmail.com', id: 1002 } }
        ]
      }
    }, 200);

    await renderComponent();
    assert.equal(Departments.associatedMembers.length, 2, '2 members associated to this department');
    this.server.post(`/itil/departments/${this.departmentId}/detach_user`, () => { }, 400);
    await Departments.associatedMembers[0].clickRemove();
    assert.ok(errorFlash.calledOnce, 'error flash message displayed for add member');
    this.server.post(`/itil/departments/${this.departmentId}/detach_user`, () => {
      assert.ok('remove member apicalled');
      return {};
    }, 200);
    await Departments.associatedMembers[0].clickRemove();
    assert.equal(Departments.associatedMembers.length, 1, 'removed a member from this department');
  });
});