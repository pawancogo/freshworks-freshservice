import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubFetch } from 'freshservice/tests/lib/stub-fetch';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import tickets from 'freshservice/mirage/fixtures/tickets';
import changes from 'freshservice/mirage/fixtures/changes';
import requesters from 'freshservice/mirage/fixtures/requesters';

class MockCurrentAccount extends Service {
  get accountData() {
    return {
      id: 1,
      marketplace: {
        global_data: {
          domain: { domainName: 'domainName', hostName: 'hostName' },
          logged_in: {
            agent: {
              available: true,
              id: 123,
              user: { active: true, email: 'abcd@gmail.com', name: 'agent name' }
            }
          }
        }
      }
    };
  }
  hasTempFeature(feature) {
    return this.accountData.temp_features && this.accountData.temp_features[feature];
  }
}

class MockCurrentAccountWithMsp extends Service {
  get msp() {
    return true;
  }
  get accountData() {
    return {
      id: 1,
      marketplace: {
        global_data: {
          domain: { domainName: 'domainName', hostName: 'hostName' },
          logged_in: {
            agent: {
              available: true,
              id: 123,
              user: { active: true, email: 'abcd@gmail.com', name: 'agent name', belongs_to_workspace_ids: [2] }
            }
          }
        }
      }
    };
  }
  hasTempFeature(feature) {
    return this.accountData.temp_features && this.accountData.temp_features[feature];
  }
}

const agent = {
  data: {
    agent_id: 4,
    available: true,
    active: true,
    address: 'some address',
    user: {
      deleted: false,
    },
    mobile_phone_number: 1234567890,
    agent_name: 'Don Joe',
  },
};

module('Unit | Service | Marketplace-Data-API', function (hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks, {
    fs: {
      marketplace: {
        errors: {
          invalidModule: "invalid module",
          invalidAttr: "invalid attribute",
        }
      }
    }
  });

  hooks.beforeEach(function () {
    this.owner.register('service:currentAccount', MockCurrentAccount);

    this.dataApi = this.owner.lookup('service:marketplace-data-api');
    this.store = this.owner.lookup('service:store');
    this.currentAccount = this.owner.lookup('service:currentAccount');
  });

  test('it exists', function (assert) {
    assert.ok(this.dataApi)
  });

  test('validation failure test', function (assert) {
    let result1 = this.dataApi.getData('dummyAttr', 'dummyPage', 'dummyContext');
    assert.equal(result1.error, 'invalid module');

    let result2 = this.dataApi.getData('dummyAttr', 'ticket', 'dummyContext');
    assert.equal(result2.error, 'invalid attribute');
  });

  test('test domainName global api', function (assert) {
    let result = this.dataApi.getData('domainName', 'ticket', 'dummyContext');
    assert.equal(result.domainName, 'domainName');
  });

  test('test loggedInUser global api', function (assert) {
    const result = this.dataApi.getData('loggedInUser', 'ticket', 'dummyContext');

    assert.equal(result.loggedInUser.user.name, 'agent name');
    assert.equal(result.loggedInUser.user.email, 'abcd@gmail.com');
    assert.true(result.loggedInUser.available);
    assert.equal(result.loggedInUser.id, 123);
  });

  test('MSP_ENV: test loggedInUser global api', function (assert) {
    this.owner.unregister('service:currentAccount');
    this.owner.register('service:currentAccount', MockCurrentAccountWithMsp);

    const result = this.dataApi.getData('loggedInUser', 'ticket', 'dummyContext');

    assert.equal(result.loggedInUser.user.name, 'agent name');
    assert.equal(result.loggedInUser.user.email, 'abcd@gmail.com');
    assert.deepEqual(result.loggedInUser.user.belongs_to_workspace_ids, [2]);
  });

  test('MSP_ENV: test department page api', function (assert) {
    this.owner.unregister('service:currentAccount');
    this.owner.register('service:currentAccount', MockCurrentAccountWithMsp);

    const department = this.store.createRecord('department', {id: 1, name: 'Dept1', headId: 1})
    
    this.store.createRecord('ticket', { id: 235, subject: 'Test Subject', type: 'Incident', departmentId: 1, department: department});
    const expectedTicket = this.store.peekRecord('ticket', '235');

    const result = this.dataApi.getData('department', 'ticket', '235');

    assert.equal(expectedTicket.department.name, result.department.name, 'Department name is fetched for msp mode');
    assert.notOk(result.department.head_id, 'Department head id will not be passed for msp mode');
  });


  test('test hostName global api', function (assert) {
    let result = this.dataApi.getData('hostName', 'ticket', 'dummyContext');
    assert.equal(result.hostName, 'hostName');
  });

  test('test ticket data api', function (assert) {
    this.store.createRecord('ticket', { id: 234, subject: 'Test Subject', type: 'Service Request', responderId: 3 });
    const expectedTicket = this.store.peekRecord('ticket', '234');

    let { ticket: actualTicketData1 } = this.dataApi.getData('ticket', 'ticket', '234'); // Existent case

    assert.equal(actualTicketData1.subject, expectedTicket.subject);                // ='Test Subject'
    assert.equal(actualTicketData1.account_id, this.currentAccount.accountData.id); // =1
    assert.equal(actualTicketData1.ticket_type, expectedTicket.type);               // ='Service Request'
    assert.equal(actualTicketData1.owner_id, expectedTicket.responderId);           // =3

    let { ticket: actualTicketData2 } = this.dataApi.getData('ticket', 'ticket', '9999999'); // Non existent case
    assert.deepEqual(actualTicketData2, {});
  });

  test('test requestedFor data api', function (assert) {
    const mockTicket1 = tickets.find((t) => t.id === 369);
    const mockTicket2 = tickets.find((t) => t.id === 370)
    this.store.createRecord('ticket', mockTicket1);
    this.store.createRecord('ticket', mockTicket2);
    this.store.createRecord('requester', requesters[0]);

    let result = this.dataApi.getData('requestedFor', 'ticket', '369');
    assert.equal(result.requestedFor.mobile, '10234567889');
    assert.equal(result.requestedFor.phone, '44345677889');
    assert.equal(result.requestedFor.name, 'Support');

    result = this.dataApi.getData('requestedFor', 'ticket', '370');
    assert.equal(result.requestedFor.mobile, '10234567889');
    assert.equal(result.requestedFor.phone, '44345677889');
    assert.equal(result.requestedFor.name, 'Support');
  });

  test('test agent data api', function (assert) {
    assert.expect(3);

    const mockTicket = tickets.find((t) => t.id === 369); // From fixtures
    let fetchStub = stubFetch();
    fetchStub.withArgs('agents/4').returns(Promise.resolve(agent));
    this.store.createRecord('ticket', mockTicket);

    let result = this.dataApi.getData('agent', 'ticket', '369');

    result.then((data) => {
      assert.equal(data.agent.id, 4);
      assert.false(data.agent.user.deleted);
      assert.equal(data.agent.user.mobile, 1234567890);
    });
  });

  // When agent API throws 'access denied' error, fetch agent data from ember store and provide
  test('test agent data api with access denied error', function (assert) {
    assert.expect(1);

    const mockTicket = tickets.find((t) => t.id === 369); // From fixtures
    let fetchStub = stubFetch();
    fetchStub.withArgs('agents/4').returns(Promise.reject({ code: 'access_denied' }));
    this.store.createRecord('ticket', mockTicket);
    this.store.createRecord('agent', { id: 4 })

    let result = this.dataApi.getData('agent', 'ticket', '369');
    result.then(data => {
      assert.equal(data.agent.user_id, 4, "Agent data is retrieved from ember store and provided for access denied agent");
    })
  });

  test('test associatedChange data api', function (assert) {
    assert.expect(3);
    const mockTicket = tickets.find((t) => t.id === 369)
    let fetchStub = stubFetch();
    fetchStub
      .withArgs('tickets/369/changes?change_type=change')
      .returns(Promise.resolve({ changes }));// stub from fixtures
    this.store.createRecord('ticket', mockTicket);

    const getDataPromise = this.dataApi.getData('associatedChange', 'ticket', '369');
    getDataPromise.then((data) => {
      let mockChange = changes[0];
      assert.equal(data.associatedChange.id, mockChange.id); // =1
      assert.equal(data.associatedChange.requester_id, mockChange.requester_id); // =2
      assert.equal(data.associatedChange.change_type, mockChange.change_type); // =1='Minor'
    });
  });

  test('test associatedChange data api with error', function (assert) {
    assert.expect(1);

    const mockTicket = tickets.find((t) => t.id === 369)
    let fetchStub = stubFetch();
    fetchStub
      .withArgs('tickets/369/changes?change_type=change')
      .returns(Promise.reject({ code: 'access_denied' }));// stub from fixtures
    this.store.createRecord('ticket', mockTicket);

    const getDataPromise = this.dataApi.getData('associatedChange', 'ticket', '369');
    getDataPromise.then((data) => {
      assert.equal(Object.keys(data.associatedChange).length, 0, "Empty object is returned when error occured in render");
    });
  });

  test('test change data api', async function (assert) {
    this.store.createRecord('change', { id: 123, subject: 'Test Subject', impact: 1, status: 2, agentId: 3 });
    const expectedChangeData = this.store.peekRecord('change', 123);

    // Does `store.peekRecord('change', 123)` internally
    const { change: actualChangeData } = this.dataApi.getData('change', 'change', 123);

    assert.equal(actualChangeData.subject, expectedChangeData.subject);      // ='Test Subject'
    assert.equal(actualChangeData.impact, expectedChangeData.impact);        // =1='Low'
    assert.equal(actualChangeData.status, expectedChangeData.status);        // =2='Open'
    assert.equal(actualChangeData.owner_id, expectedChangeData.agentId);     // =3
    assert.equal(actualChangeData.owner_id, expectedChangeData.responderId); // =3 as `responderId` is the alias of `agentId`
  });

  test('test data api for change default planning fields', async function (assert) {
    await this.store.createRecord('change-planning-field', {
      name: 'change_impact',
      changeId: 1,
      descriptionText: "Change impact description"
    });
    let result = this.dataApi.getRecord('change_impact', 1);
    assert.equal(result, "Change impact description", "Change plannning field is fetched prperly")
  })

  test('test change data api with attachment', async function (assert) {
    this.attachment = this.store.createRecord('itilAttachment', {
      'id': 1,
      'content': 'data:application/vnd.openxmlformats-officedocument.wordprocessingml.document;base64,c2FtcGxlLmRvY3g=',
      'content_updated_at': 1687241474,
      'content_file_name': 'sample.docx',
      'content_file_size': 11,
      'attachmentUrl': 'https://www.w3.org/WAI/ER/tests/xhtml/testfiles/resources/pdf/dummy.pdf',
      'content_content_type': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
    });
    this.store.createRecord('change', { id: 123, subject: 'Test Subject', impact: 1, status: 2, agentId: 3, attachments: [this.attachment] });
    const expectedChangeData = this.store.peekRecord('change', 123);

    // Does `store.peekRecord('change', 123)` internally
    const { change: actualChangeData } = this.dataApi.getData('change', 'change', 123);
    assert.equal(actualChangeData.attachments[0].id, expectedChangeData.attachments.firstObject.id, "Formatted attachment is present");
  })

  test('test account id is appended to custom fields name while fetching ticket data via ticket data api ', function (assert) {
    this.store.createRecord('ticket', {
      id: 5,
      customFields: {
        sec_1_dep_l2: null,
        cust_dep_l3: 'it 1',
        sec_3_dep_1_l2: 'subcategory 1',
        sec_3_dep_1_l3: 'item 1',
        cust_sec_parent_dd: 'Second Choice',
        msf_cust_multi_dd: ['Qux', 'Bar', 'Baz']
      }
    });

    const expectedTicket = this.store.peekRecord('ticket', '5');
    let { ticket: actualTicketData } = this.dataApi.getData('ticket', 'ticket', '5'); // Existent case
    assert.equal(Object.keys(expectedTicket.customFields)[0].concat('_1'), Object.keys(actualTicketData.custom_field)[0], "Custom fields is appended with account id");
  });

  test('test requesterAssets data api if requester data is not found ', function (assert) {
    const mockTicket = tickets.find((t) => t.id === 369);
    this.store.createRecord('ticket', mockTicket);
    this.store.createRecord('requester', requesters[0]);

    let result = this.dataApi.getData('requesterAssets', 'ticket', '369');

    assert.equal(result.error, 't:fs.common.not_set:()');
  });

  test('test ticketInventory data api', function (assert) {
    assert.expect(4);

    const mockTicket = tickets.find((t) => t.id === 369);
    const mockResponse = {
      data: [
        {
          item_id: 101,
          item_name: 'Laptop-001',
          item_user_id: 5,
          item_agent_id: 3,
          category: 'Asset',
          item_impact: 'low',
          created_at: '2026-01-01T00:00:00Z',
          updated_at: '2026-01-02T00:00:00Z'
        }
      ],
      meta: { total_count: 1, page: 1, per_page: 30 }
    };

    let fetchStub = stubFetch();
    fetchStub
      .withArgs('tickets/369/associated-cis?association_type=cis&page=1&per_page=30')
      .returns(Promise.resolve(mockResponse));
    this.store.createRecord('ticket', mockTicket);

    const result = this.dataApi.getData('ticketInventory', 'ticket', '369');
    result.then((data) => {
      assert.equal(data.ticketInventory[0].id, 101, 'CI id is mapped from item_id');
      assert.equal(data.ticketInventory[0].name, 'Laptop-001', 'CI name is mapped from item_name');
      assert.equal(data.ticketInventory[0].impact, 'low', 'CI impact is mapped correctly');
      assert.equal(data.ticketInventory[0].category, 'Asset', 'CI category is mapped correctly');
    });
  });

  test('test ticketInventory data api with error returns empty array', function (assert) {
    assert.expect(1);

    const mockTicket = tickets.find((t) => t.id === 369);
    let fetchStub = stubFetch();
    fetchStub
      .withArgs('tickets/369/associated-cis?association_type=cis&page=1&per_page=30')
      .returns(Promise.reject({ code: 'not_found' }));
    this.store.createRecord('ticket', mockTicket);

    const result = this.dataApi.getData('ticketInventory', 'ticket', '369');
    result.then((data) => {
      assert.deepEqual(data.ticketInventory, [], 'Returns empty array on error since ticketInventory is in arrayResponseBackendApis');
    });
  });

  test('MSP_ENV: test contact page requester data api for msp enabled scenario', function (assert) {
    const requester = requesters[0];
    this.store.createRecord('requester', requester);

    let { requester: requesterData } = this.dataApi.getData('requester', 'contact', requesters[0].id); // Existent case

    assert.equal(requesterData.name, requester.name, 'Requester name is given correctly based on the passed contact as page param');
    assert.equal(requesterData.email, requester.email);
  });

  test('MSP_ENV: test contact page department data api for msp enabled scenario', function (assert) {
    this.owner.unregister('service:currentAccount');
    this.owner.register('service:currentAccount', MockCurrentAccountWithMsp);
    const requester = requesters[0];
    requester.departmentId = { id: 1 };
    const department = this.store.createRecord('department', {id: 1, name: 'Dept1', headId: 1});
    this.store.createRecord('requester', requester);

    let { department: departmentData } = this.dataApi.getData('department', 'contact', requesters[0].id); // Existent case

    assert.equal(departmentData.name, department.name, 'Department name is given correctly based on the passed contact as page param');
    assert.equal(departmentData.id, department.id);
  });
});
