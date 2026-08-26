import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';
import { settled } from '@ember/test-helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

// Mock Service Class for CurrentUser
class MockCurrentUser extends Service {
  hasScopedAbilities(abilities) {
    return abilities.includes('reply_ticket'); // Mock user permission
  }
  hasAbility() {
    return true; // Always return true for tests
  }
}

// Mock Service Class for CurrentAccount
class MockCurrentAccount extends Service {
  hasFeature() {
    return true; // Mock feature check
  }
	hasTempFeature() {
		return false;
	}
}

class MspMockCurrentAccount extends Service {
  hasFeature() {
    return true; // Mock feature check
  }
	hasTempFeature(feature) {
		return feature === 'msp_canned_resp_ui_v2';
	}
}

// Mock Service Class for Workspaces
class MockWorkspaces extends Service {
  getWorkspaceObjectById() {
    return { preferences: { personalized_email_replies: true } }; // Mock workspace preferences
  }
}

// Mock Service Class for PropertyForm
class MockPropertyForm extends Service {
  constructor() {
    super(...arguments);
    this.brExcludedStatusFieldChoices = []; // Initialize with an empty array
  }
}

// Test Suite
module('Unit | Service | conversation', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
  
  let service;

  hooks.beforeEach(function() {
    // Register mock services
    this.owner.register('service:currentUser', MockCurrentUser);
    this.owner.register('service:currentAccount', MockCurrentAccount);
    this.owner.register('service:workspaces', MockWorkspaces);
    this.owner.register('service:propertyForm', MockPropertyForm);

    // Look up the conversation service
    service = this.owner.lookup('service:conversation');
  });

  test('it exists', function(assert) {
    assert.ok(service);
  });

  test('sendAndSetAsOpts returns filtered options', function(assert) {
    service.ticketStatuses = [{ id: 1 }, { id: 2 }, { id: 3 }];
    service.hiddenSendAndSetAsOpts = [2];
    service.propertyForm.brExcludedStatusFieldChoices = [{ id: 1 }];
    
    let options = service.sendAndSetAsOpts;
    assert.deepEqual(options.map(opt => opt.id), [3], 'Only the option with id 3 is returned');
  });

  test('sendAndSetAsOpts returns all options when no exclusions', function(assert) {
    service.ticketStatuses = [{ id: 1 }, { id: 2 }, { id: 3 }];
    service.hiddenSendAndSetAsOpts = [];
    service.propertyForm.brExcludedStatusFieldChoices = [];
    
    let options = service.sendAndSetAsOpts;
    assert.deepEqual(options.map(opt => opt.id), [1, 2, 3], 'All options are returned when there are no exclusions');
  });

  test ('canShowCannedResponses returns true always', function(assert) {
    assert.ok(service.canShowCannedResponses, 'Canned responses is shown');
  });

	test ('MSP_ENV: canShowCannedResponses returns true in msp mode', function(assert) {
    this.owner.unregister('service:currentAccount', MockCurrentAccount);
		this.owner.register('service:currentAccount', MspMockCurrentAccount);
		assert.ok(service.canShowCannedResponses, 'Canned responses is shown');
  });

  test('splitConversation uses server error message on split failure', async function (assert) {
    assert.expect(3);

    const dangerFlashSpy = spyFlashMessage('danger');

    const conversation = { id: 123 };
    const ticketModel = {
      splitTicket: () => Promise.reject({ errors: [{ detail: { message: 'CC limit reached' } }] })
    };

    service.toggleConfirmSplitTicket = true;
    service.splitConversation(conversation, ticketModel, () => { });
    await settled();

    assert.false(service.toggleConfirmSplitTicket, 'confirm split flag is reset');
    assert.true(dangerFlashSpy.calledOnce, 'danger flash is called once');
    assert.true(dangerFlashSpy.calledWith('CC limit reached'), 'server error message is shown');
  });
});