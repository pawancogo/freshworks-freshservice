import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import RequesterProfileSlider from 'freshservice/tests/pages/components/app-components/requester-info/requester-profile-slider';
import AttachmentsWidget from 'freshservice/tests/pages/components/module-tickets/attachments-widget';
import { TOAST_MESSAGES } from 'freshservice/constants/workspace/common';
import { A } from '@ember/array';

module('Integration | Component | app-components/requester-info/requester-profile-slider', function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);

    const TICKET_ID = 12;
    const REQUESTER_ID = 123;

    hooks.beforeEach(async function() {
        stubCurrentAccount();
		stubCurrentUser(PLAY_GOD_USER);

        this.store = this.owner.lookup('service:store');
        this.moment = this.owner.lookup('service:moment');
        this.flashMessages = this.owner.lookup('service:flashMessages');
        this.moment.setLocale('en');
        this.server.loadFixtures("tickets");
        this.server.loadFixtures("users");

        const ticket = await this.server.create('ticket', { id: TICKET_ID });
        const requester = await this.server.create('requester', { id: REQUESTER_ID });
        this.store.pushPayload({ ticket: { ...ticket.toJSON(), requester: requester.toJSON() } });
        const ticketModel = this.store.peekRecord('ticket', TICKET_ID);

        this.set('ticketModel', ticketModel);
        this.set('requester', ticketModel.requester);
        this.set('closeModal', () => {});
        this.set('reportingManager', { id: 1, name: 'Pugazh' });
        this.set('modalTriggerId', 'req-profile-slider-trigger');
    });

    const renderComponent = async function() {
        await render(hbs`
         <AppComponents::RequesterInfo::RequesterProfileSlider
            @requester={{this.requester}}
            @ticketModel={{this.ticketModel}}
            @toggleModal={{true}}
            @closeModal={{this.closeModal}}
            @reportingManager={{this.reportingManager}}
            @modalTriggerId={{this.modalTriggerId}}
         />
        `);
    };

    test('should render user fields and tabs', async function(assert) {
        assert.expect(2);
        await renderComponent();
        await settled();

        assert.ok(RequesterProfileSlider.isVisible, 'Requester profile slider is visible');
        assert.strictEqual(RequesterProfileSlider.tabs.length, 2, 'Requester profile slider has two tabs');
    });

    test('should switch between tabs', async function(assert) {
        assert.expect(3);
        await renderComponent();
        await settled();

        assert.strictEqual(RequesterProfileSlider.tabs.length, 2, 'Requester profile slider has two tabs');
        assert.ok(RequesterProfileSlider.tabs[0].isActive, 'Recent tickets tab is active');

        await RequesterProfileSlider.tabs[1].click();
        assert.ok(RequesterProfileSlider.tabs[1].isActive, 'Documents tab is active');
    });

    test('should open preview on click attachment', async function(assert) {
        assert.expect(3);
        await renderComponent();
        await settled();

        await RequesterProfileSlider.tabs[1].click();
        assert.ok(RequesterProfileSlider.tabs[1].isActive, 'Documents tab is active');

        await RequesterProfileSlider.attachments[0].click();
        await settled();

        assert.ok(AttachmentsWidget.isPdfPreviewVisible, 'Attachment preview is visible');
        
        await AttachmentsWidget.clickAttachmentPreviewCloseButton();
        assert.notOk(AttachmentsWidget.isPdfPreviewVisible, 'Attachment preview is not visible');
    });

    test('should throw error on api failures', async function(assert) {
        assert.expect(2);
        const failureToastrSpy = spyFlashMessage("danger");
        this.server.get('/api/_/tickets', () => { throw new Error('api failed'); });
        this.server.get('/api/_/tickets/:id/recent_tickets', () => { throw new Error('api failed'); });
        this.server.get('/api/_/users/:id/requested-documents', () => { throw new Error('api failed'); });
        await renderComponent();
        await settled();

        assert.ok(failureToastrSpy.calledThrice, "3 apis failed");
        assert.ok(failureToastrSpy.calledWithExactly(this.intl.t(TOAST_MESSAGES.GENERIC_ERROR)), "Api failed");
    });

    module('timeline tab', function(hooks) {
        hooks.beforeEach(function() {
            stubCurrentAccount({ temp_features: A(['esm_req_profile_timeline']) });
            stubCurrentUser(PLAY_GOD_USER);
        });

		test('TC-61815472: Verify timeline section is located within the Requester Profile slider/page', async function(assert) {
            assert.expect(3);
            await renderComponent();
            await settled();

            assert.strictEqual(RequesterProfileSlider.tabs.length, 3, 'Should render three tabs when timeline feature is enabled');
            assert.ok(RequesterProfileSlider.tabs[0].isActive, 'Timeline tab is active by default as first tab');
            const timelinePane = find('#panel_timeline');
            assert.ok(timelinePane?.classList.contains('selected'), 'Timeline pane is rendered and selected');
        });

        test('should not show timeline tab when esm_req_profile_timeline feature is disabled', async function(assert) {
            assert.expect(1);
            stubCurrentAccount({ temp_features: [] });
            await renderComponent();
            await settled();

            assert.strictEqual(RequesterProfileSlider.tabs.length, 2, 'Should render only two tabs without timeline feature');
        });

        test('should render the React MFE host element inside the timeline pane', async function(assert) {
            assert.expect(2);
            await renderComponent();
            await settled();

            const timelineHost = find('.requester-profile-timeline-host');
            assert.ok(timelineHost, 'React MFE host element is rendered');
            assert.ok(
                find(`#requester-profile-timeline-${REQUESTER_ID}`),
                'Timeline DOM element has the correct requester-specific id'
            );
        });

        test('Verify switching between Timeline and other tabs preserves timeline state', async function(assert) {
            assert.expect(6);
            await renderComponent();
            await settled();

            assert.strictEqual(RequesterProfileSlider.tabs.length, 3, 'Three tabs are rendered');
            assert.ok(RequesterProfileSlider.tabs[0].isActive, 'Timeline tab is active by default');

            await RequesterProfileSlider.tabs[1].click();
            assert.ok(RequesterProfileSlider.tabs[1].isActive, 'Recent tickets tab is active after click');
            assert.notOk(RequesterProfileSlider.tabs[0].isActive, 'Timeline tab is no longer active');

            await RequesterProfileSlider.tabs[2].click();
            assert.ok(RequesterProfileSlider.tabs[2].isActive, 'Documents tab is active after click');
            assert.notOk(RequesterProfileSlider.tabs[1].isActive, 'Recent tickets tab is no longer active');
        });
    });
});


