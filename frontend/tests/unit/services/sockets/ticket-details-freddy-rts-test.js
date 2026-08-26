import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

const STUB_USER = {
    userId: 1,
};
const STUB_ACCOUNT = {
    id: 1,
    isFreddyCopilotEnabled: true
};
const ticketDisplayId = '1';
const CHANNEL_KEY = 'fs_ticket_details_acknowledgement';


module('Unit | Service | sockets/ticket-details-freddy-rts', function (hooks) {
    setupTest(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

    hooks.beforeEach(function () {
        stubCurrentAccount(STUB_ACCOUNT);
        stubCurrentUser(STUB_USER);
        const ticketDetailsFreddyRTS = this.owner.factoryFor('service:sockets.ticket-details-freddy-rts');
        const service = ticketDetailsFreddyRTS.create()
        const sinon = getSinonContext();
        const stubTicketDetailsFreddyRts = {
            setContext: sinon.spy(),
            removeContext: sinon.spy()
        };
        const setUpReferencesSpy = sinon.spy();
        const stubSetupReferences = () => {
            sinon.stub(service, '_socketActionsRts').value(stubSocketRts);
            setUpReferencesSpy();
        }
        const stubSocketRts = {
            isIniting: true,
            isInited: true,
            areChannelsSubscribed: true,
            fetchRTSAccountInfo: sinon.spy(),
            unsubscribeChannels: sinon.spy(),
            subscribeToChannels: sinon.spy()
        };
        setProperties(this, {
            service,
            sinon,
            stubTicketDetailsFreddyRts,
            setUpReferencesSpy,
            stubSetupReferences,
            stubSocketRts
        });
    });
    test('when Acknowledge - intent is initialized', function (assert) {
        this.service.setContext(this.socketRtsInstance);
        assert.deepEqual(this.service.socketActionsRts, this.socketRtsInstance);
        this.service.channels(ticketDisplayId);
        assert.ok(this.service.getChannelName(CHANNEL_KEY).includes(`fs_ticket_details_acknowledgement_${ticketDisplayId}_${STUB_USER.userId}`), 'returns channel name successfully');
    });
});
