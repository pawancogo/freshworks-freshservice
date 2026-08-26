import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Requester from 'freshservice/tests/pages/components/app-components/requester-info/requester';
import { A } from "@ember/array";
import { stubNativeService } from "freshservice/tests/lib/stub-native-service";


//This wormhole element is not available in this component, so while testing ember wormhole throws error such as 
//ember-wormhole failed to render because the element is not in the DOM, In order to prevent that we adding it in the 
//wormhole element in the body element
const appendWormholeElem = () => {
    let sfbContainer = document.createElement('div');
    sfbContainer.id = 'sfb-container-wrapper';
    
    let testingContainer = document.querySelector('#ember-testing');
    testingContainer.append(sfbContainer);
}

//remove the above sfb-container-wrapper element
const removeWormholeElem = () => {
   let sfbContainer = document.querySelector('#sfb-container-wrapper');
    
    let testingContainer = document.querySelector('#ember-testing');
    testingContainer.removeChild(sfbContainer);
}

module('Integration | Component | app-components | requester-info | salesforce', function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);

    async function selectSalesforce() {
        await Requester.clickCrmSwitchDropdown();
        await Requester.clickCrmSalesforceItem();
    }
    
    hooks.beforeEach(async function(){
        appendWormholeElem();
        this.store = this.owner.lookup('service:store');
        this.server.loadFixtures("tickets");
        this.server.loadFixtures("users");

        const mockTicket = A(this.server.db.tickets).findBy("display_id", 375);
        const mockTicketData = {
            ...mockTicket,
            requesterId: mockTicket.requester_id
        }
        this.set('model', mockTicketData);
      });

    hooks.afterEach(function () {
        removeWormholeElem();
    })

    test('should load salesforce on selection and render initial UI', async function(assert) {
        stubNativeService(['salesforce']); // salesforce

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @listAppsFetched = {{true}}/>`)
        await selectSalesforce();

        assert.equal(Requester.salesforceSectionCount, 2);
        assert.equal(Requester.salesforceFields, 5);
        assert.notOk(Requester.isSalesforceViewMoreVisible)

    })

    test('should show three salesforce section, and show more button', async function(assert) {
        stubNativeService(['salesforce']); // salesforce
        const model = this.model;
        this.set('model', {
            ...model,
            displayId: 2 // have 3 different salesforce sections
        });

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @listAppsFetched = {{true}}/>`)
        await selectSalesforce();

        assert.equal(Requester.salesforceSectionCount, 3);
        assert.ok(Requester.isSalesforceViewMoreHidden)
    })

    test('show formatted address if address field in salesforce', async function(assert) {
        stubNativeService(['salesforce']); // salesforce
        const model = this.model;
        this.set('model', {
            ...model,
            displayId: 3 
        });

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @listAppsFetched = {{true}}/>`)
        await selectSalesforce();

        assert.equal(Requester.salesforceFieldsContent.length, 6);
        const lastField = Requester.salesforceFieldsContent[Requester.salesforceFieldsContent.length-1];
        assert.equal(lastField.key, "Formatted Address")
        assert.equal(lastField.value, "MailingStreet, MailingState, MailingCity, MailingCountry")
    })
    test('show user not in salesforce if data not in salesforce', async function(assert) {
        stubNativeService(['salesforce']); // salesforce
        const model = this.model;
        this.set('model', {
            ...model,
            displayId: 6 // no data 
        });

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @listAppsFetched = {{true}}/>`)
        await selectSalesforce();

        assert.equal(Requester.salesforceInfo, this.intl.t('fs.native-integrations.common.cannot_find_user', {"appName":"Salesforce","requester":"Praveen"}))
    })
    test('show error section in salesforce, if there is error', async function(assert) {
        stubNativeService(['salesforce']); // salesforce
        const model = this.model;
        this.set('model', {
            ...model,
            displayId: 500
        });

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @listAppsFetched = {{true}}/>`)
        await selectSalesforce();

        assert.equal(Requester.salesforceError, this.intl.t('fs.native-integrations.common.internal_server', 
                                    {"appName" : `${this.intl.t('fs.native-integrations.salesforce.app_name', {"appName":"salesforce","domain":"https://ap6.salesforce.com","errorMessage":"Internal error"})}`, 
                                    "domain":"https://ap6.salesforce.com","errorMessage":"Internal error"}))
    })

    test('should resolve dot-notation relationship fields like Account.Name', async function(assert) {
        stubNativeService(['salesforce']); // salesforce
        const model = this.model;
        this.set('model', {
            ...model,
            displayId: 4 // fixture with Account.Name in contact_fields
        });

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @listAppsFetched = {{true}}/>`)
        await selectSalesforce();

        const fields = Requester.salesforceFieldsContent;
        // fixture 4: contact_fields = "Name,Email,Account.Name"
        // after removing Name: [Email (index 0), Account_Name (index 1)]
        assert.equal(fields.length, 2, 'should render 2 fields (Email and Account.Name)');
        assert.equal(fields[1].key, 'Account Name', 'Account Name label should be resolved from dot-notation field');
        assert.equal(fields[1].value, 'FS1', 'Account.Name should resolve nested Account object value');
    })
    
});