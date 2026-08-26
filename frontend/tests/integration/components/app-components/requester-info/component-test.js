import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, settled } from '@ember/test-helpers';
import { sendEvent } from '@ember/object/events';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Requester from 'freshservice/tests/pages/components/app-components/requester-info/requester';
import RequesterProfileSlider from 'freshservice/tests/pages/components/app-components/requester-info/requester-profile-slider';
import recentTickets from "freshservice/mirage/fixtures/recent-tickets";
import { A } from "@ember/array";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubNativeService } from "freshservice/tests/lib/stub-native-service";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import Service from '@ember/service';
import moment from 'moment';
class MockService1 extends Service {
    interfaceFormProperties = {
        ticket: {
            'skype-defaultApp': true
        }
    }
}
class MockFieldsService extends Service {
	ticketStatusActiveChoicesIds = [2, 3, 4];
}

const DEF_TIME_FORMAT = 'h:mm A';
const DEFAULT_START_TIME = '12:00 AM';
const DEFAULT_END_TIME = '12:30 AM';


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

module('Integration | Component | app-components | requester-info', function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(async function () {
        appendWormholeElem();
        this.owner.register('service:marketplaceAdapter', MockService1);
        this.owner.register('service:moduleFields', MockFieldsService);

        this.store = this.owner.lookup('service:store');
        this.moment = this.owner.lookup('service:moment');
        this.moment.setLocale('en');
        this.server.loadFixtures("tickets");
        this.server.loadFixtures("users");

        const mockTicket = A(this.server.db.tickets).findBy("display_id", 375);
        const mockUser = A(this.server.db.users).findBy("id", mockTicket.requester_id.toString());
        const mockTicketData = {
            ...mockTicket,
            requesterId: mockTicket.requester_id
        }

        const mockNewTicket = A(this.server.db.tickets).findBy("display_id", 16);
        const mockNewTicketData = {
            ...mockNewTicket,
            requesterId: mockNewTicket.requester_id
        }

        this.set('model', mockTicketData);
        this.set('user', mockUser);
        this.set('newModel', mockNewTicketData);

        this.set('currentDate', new Date(new Date().setHours(0, 0, 0, 0)))
    });

    hooks.afterEach(function () {
        removeWormholeElem();
    })

    test('should not open requester details page on load', async function(assert) {

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}}/>`);

        assert.notOk(Requester.isDetailsHidden);
    });

    test('should not show skype button when no phone number available', async function(assert) {

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @moduleLocation = "ticket_sidebar" @listAppsFetched = {{true}}/>`);
        await Requester.clickViewMoreBtn();

        assert.notOk(Requester.isSkypeBtnVisible, 'Skype Button not Visible')
    });


    test('should remove details on clicking chevron', async function(assert) {

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}}/>`);
        // let button = this.element.querySelector('requester-widget');

        if (!Requester.isDetailsHidden){
            await Requester.clickChevron();
        }
        await Requester.clickChevron();

        assert.strictEqual(Requester.isDetailsHidden, false, 'details are invisible on clicking the chevron');
        // assert.strictEqual(Requester.requesterWidgetOpened, true);
    });

    test('should not show skype button when no phone number available', async function(assert) {

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }} @moduleLocation = "ticket_sidebar" @listAppsFetched = {{true}} />`);
        await Requester.clickViewMoreBtn();

        assert.notOk(Requester.isSkypeBtnVisible, 'Skype Button not Visible')
    });

    test('should not show recent tickets link if recent tickets are not present', async function(assert){
        this.set("model.recentTickets", () => ([]));
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model }}  @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}}/>`);

        if (!Requester.isDetailsHidden){
            await Requester.clickChevron();
        }
        await Requester.clickChevron();

        assert.strictEqual(Requester.isRecentTicketsHidden, true, 'Recent Tickets link not visible when no recent tickest are present');

    });

    test('should show change CRM apps dropdown, if more then 1 CRM apps installed', async function(assert) {
        stubNativeService(['salesforce']);
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);
        assert.ok(Requester.isCrmSwitchDropdownVisible);
    })

    test('should hide change CRM apps dropdown, if only 1 CRM apps', async function(assert) {
        stubNativeService([]);
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);
        assert.notOk(Requester.isCrmSwitchDropdownVisible);
    })

    test('should show schedule meeting link with requester', async function(assert) {
        stubNativeService(['office365']);
        this.server.get(`https://${window.location.hostname}/integrations/office_calendar/meeting_timings`, () => {
            return {
                response: { meetingTimeSuggestions: [] }
            }
        });
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);
        await Requester.office365MeetingFormBtnClick();
        assert.ok(Requester.isOffice365BlockVisible, 'schedule meeting link is visible');
    });

    test('should disable schedule meeting with requester button when allow_schedule_meeting is disabled', async function(assert) {
        stubNativeService(['office365']);
        this.server.get('/api/_/application/:app_name/widget', (schema, request) => {
          let app_name = request.params.app_name;

          if(app_name === 'office365') {
            let office365Data = A(schema.db.nativeIntegrations);
            let res = office365Data[0].office365AppWidgetData;
            res.widget_data.app_info.configs.allow_schedule_meeting = false;
            return res;
          }
        });
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);
        let office365ScheduleMeetingBtn = document.querySelector('[data-test-field-name=O365-schedule-meeting-with-requester-btn]');
        assert.true(office365ScheduleMeetingBtn.hasAttribute('disabled'), 'Schedule meeting button is disabled when allow_schedule_meeting is disabled');
    });

    test('should not disable schedule meeting with requester button when allow_schedule_meeting is enabled', async function(assert) {
        stubNativeService(['office365']);
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);
        let office365ScheduleMeetingBtn = document.querySelector('[data-test-field-name=O365-schedule-meeting-with-requester-btn]');
        assert.false(office365ScheduleMeetingBtn.hasAttribute('disabled'), 'Schedule meeting button is not disabled when allow_schedule_meeting is enabled');
    });


    test('clicking meeting link should render office365 meeting times modal', async function(assert) {
        stubNativeService(['office365']);
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);

        await Requester.clickChevron();

        await Requester.clickScheduleMeetingLink();

        assert.ok(Requester.isOfficeCalendarModal, 'office365 calendar modal is visible');

        assert.ok(Requester.isDateFieldVisible);

        assert.ok(Requester.isStartTimeFieldVisible);

        assert.ok(Requester.isEndTimeFieldVisible);

        assert.ok(Requester.isMeetingSlotVisible);
    });

    test('check the scheduled date and time', async function (assert) {
        stubNativeService(['office365']);
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);

        await Requester.clickChevron();

        await Requester.clickScheduleMeetingLink();

        assert.equal(new Date(Requester.dateFieldValue).toDateString(), this.currentDate.toDateString(), "Scheduled Date is current date");

        let startTime = moment(Requester.startTimeValue, DEF_TIME_FORMAT).toDate().getMinutes();
        let endTime = moment(Requester.endTimeValue, DEF_TIME_FORMAT).toDate().getMinutes();

        assert.equal(Math.abs(startTime - endTime), 30, 'Time interval is 30');
    });


    test('should schedule a meeting with requester', async function(assert) {
        stubNativeService(['office365']);
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}}/>`);

        await Requester.clickChevron();

        await Requester.clickScheduleMeetingLink();

        await Requester.clickMeetingSlot();

        await Requester.clickScheduleBtn();

        assert.ok(Requester.isMeetingScheduledLinkVisible, 'Meeting scheduled with Requester');

        // await click('.view-btn')
        await Requester.clickViewMoreBtn()

        assert.equal(new Date(Requester.meetingScheduledDateValue).toDateString(), this.currentDate.toDateString());

        assert.equal(Requester.meetingScheduledTimeValue, `${DEFAULT_START_TIME} - ${DEFAULT_END_TIME}`);
    });

    skip('skype for business test case', async function(assert) {
        stubNativeService(['sfb']);
        await render(hbs`<AppComponents::RequesterInfo
            @ticketModel    = {{this.model}}
            @moduleLocation = "ticket_sidebar"
            @listAppsFetched = {{true}}
        />`);

        await Requester.clickViewMoreBtn();

        await waitFor('.skype-block', { timeout: 2000 });

        assert.ok(Requester.isSfbBtnVisible, 'should show skype for business');

        await Requester.clickSfbBtn();

        assert.ok(Requester.isSfbContainerVisible, 'skype for business chat bar is visible');

        assert.equal(Requester.chatReqNameValue, this.user.name);

        assert.ok(Requester.isSfbMinBtnVisible);

        assert.ok(Requester.isSfbCloseBtnVisible);

        await Requester.clickSfbCloseBtn();

        assert.notOk(Requester.isSfbContainerVisible, 'skype for business chat bar is not visible after clicking close btn');

        assert.ok(Requester.isSkypeModalVisible, 'skype for business modal is visible');

        await Requester.clickSfbBtn();

        await Requester.clickSfbMinBtn();

        assert.notOk(Requester.isSfbContainerVisible, 'skype for business chat bar is not visible after clicking minimize btn');

    });

    test('should open requester profile slider', async function(assert) {
        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.newModel}} @moduleLocation = "ticket_sidebar" @listAppsFetched = {{true}} />`);
        await Requester.clickViewMoreBtn();

        await settled();
        
        assert.ok(RequesterProfileSlider.isVisible, 'Requester profile slider is visible');
        
        await RequesterProfileSlider.close();

        assert.notOk(RequesterProfileSlider.isVisible, 'Requester profile slider is not visible');
    });

    test('should not do inline expand on reqInfoWidgetTrigger event', async function(assert) {
        stubNativeService(['office365']);

        await render(hbs`<AppComponents::RequesterInfo @ticketModel={{this.model}} @moduleLocation="ticket_sidebar" @listAppsFetched = {{true}} />`);
        
        sendEvent(this.owner.lookup('service:widgets-sidebar'), 'reqInfoWidgetTrigger', ['office365']);
        
        await settled();
        
        const el = document.querySelector('[data-test-id="test-requester-details"]');
        assert.strictEqual(getComputedStyle(el).visibility, 'hidden', 'Inline Requester details was hidden');
    });

    
});
