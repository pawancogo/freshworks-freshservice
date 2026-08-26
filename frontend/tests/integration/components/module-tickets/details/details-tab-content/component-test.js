import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setProperties } from '@ember/object';
import detailsTab from 'freshservice/tests/pages/components/module-tickets/details-tab';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import AttachmentsWidget from 'freshservice/tests/pages/components/module-tickets/attachments-widget';

const testCurrentUser = {
	scoped_privileges: { 0: ['similar_incident_suggester'], 1: [], 2: [], 3: [] }
};

const testCurrentAccount = {
	features: ['predictive_intelligence'],
	isFreddyCopilotEnabled: true,
	isSimilarIncidentSuggesterEnabled: true
}

module('Integration | Component | module-tickets/details/details-tab-content', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		stubCurrentUser(PLAY_GOD_USER);
		this.store = this.owner.lookup('service:store');
    this.server.loadFixtures('tickets');
		this.store.pushPayload({ workspace: workspaceListData.workspaces });
    this.updateAttachmentListState = () => {};
	});

    test('Should show description, conversations and conversation action components ', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 375);
		this.model = mockTicket;
        this.updateConversationList = {};
        this.conversationsCallback = {};
        this.additionalOps = { isServiceRequest: false }
        await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @additionalOps={{this.additionalOps}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);
        assert.ok(detailsTab.descriptionContainerExists);
        assert.equal(detailsTab.createAndViewInsightBtn.createArticle.attribute, 'abc.com/a/knowledge-insights?cueId=349&showCueDetails=true');
        assert.ok(detailsTab.conversationsExists);
        assert.ok(detailsTab.conversationActionsExists);
    });

    test('shoould not show description container if ticket doesnt have description and attachment', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 15);
		this.model = mockTicket;
        assert.notOk(detailsTab.descriptionContainerExists);
    });

    test('should show description container if ticket doesnt have description or attachment', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 16);
		this.model = mockTicket;
        assert.notOk(detailsTab.descriptionContainerExists);
    });

    test('Should show description component with the email delivery failed notifcation banner ', async function(assert) {
        const mockTicket = await this.store.findRecord('ticket', 375);
        mockTicket.emailNotificationFailure = true;
        setProperties(this, {
            model: mockTicket,
            additionalOps: { isServiceRequest: false },
        });
        await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @additionalOps={{this.additionalOps}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);
        assert.ok(detailsTab.descriptionContainerExists);
        assert.ok(detailsTab.emailNotificationFailureDescriptionBannerExists);
        assert.equal(detailsTab.emailDeliveryFailedBannerText, this.intl.t("fs.common.email_notification_failed_status"));
    });

    test('Should not show Freddy Suggestions Banner if there are no similar tickets suggested', async function(assert) {
      stubCurrentAccount(testCurrentAccount);
      stubCurrentUser(testCurrentUser);
      const mockTicket = await this.store.findRecord('ticket', 342);
      setProperties(this, { model: mockTicket });
      await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}}/>`);
      assert.notOk(detailsTab.freddySuggestionBanner.isVisible);
    });

    test('should show something went wrong in similar tickets banner if the similar ticket suggestions API fails', async function (assert) {
      stubCurrentAccount({...testCurrentAccount, isMultiWorkspaceMode: true});
      stubCurrentUser(testCurrentUser);
      this.server.get('/api/_/tickets/:id/similar-ticket-suggestions', { }, 500);
      this.server.get('api/_/tickets/:id/freddy_suggestions', [], 200);
      const failureToastrSpy = spyFlashMessage('danger');
      const mockTicket = await this.store.findRecord('ticket', 340);
      this.set('model', mockTicket);

      await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);

      assert.ok(await failureToastrSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'Expected failure toastr is shown');
      assert.notOk(detailsTab.freddySuggestionBanner.isVisible);
    });

    test('Should show Freddy Suggestions Banner', async function(assert) {
        const rcaTestCurrentAccount = {
            features: ['predictive_intelligence'],
            isFreddyCopilotEnabled: true,
            isSimilarIncidentSuggesterEnabled: true,
            hasFreddyConfig: () => true
        }
        stubCurrentAccount(rcaTestCurrentAccount);
        stubCurrentUser(testCurrentUser);
        const currentUser = this.owner.lookup('service:current-user');
        getSinonContext().stub(currentUser, 'isCopilotSidebarEnabled').returns(false);

        const mockTicket = await this.store.findRecord('ticket', 181);
				mockTicket.set('assocChangeCausesIds', []);
        setProperties(this, { model: mockTicket });

        await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);

        assert.ok(detailsTab.freddySuggestionBanner.isVisible);
        assert.equal(detailsTab.freddySuggestionBanner.details.objectAt(0).linkSection.count.text, 3, 'Count is shown in freddy suggestions banner');
    });

    test('Should trigger edit item inside sr ticket details page', async function(assert) {
        const TEST_ACCOUNT = { features: ['service_catalog'] };
        const mockTicket = await this.store.findRecord('ticket', 12);

        this.server.loadFixtures('requestedItems');
        this.server.loadFixtures('service-items');

        stubCurrentAccount(TEST_ACCOUNT);
        setProperties(this, { model: mockTicket });

        await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);
        await detailsTab.clickRequestedItemMoreBtn();
        await detailsTab.clickRequestedItemEditBtn();

        assert.dom(detailsTab.requestedItemEditName).exists('requested item is visible in edit form');
    })

    test('Should show view more button on ticket description', async function (assert) {
      const mockTicket = await this.store.findRecord('ticket', 10);
      this.set('model', mockTicket);

      await render(
        hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`
      );

      await detailsTab.viewMoreBtn();
      assert.equal(detailsTab.viewMoreText, 't:fs.common.view_less:()');

      await detailsTab.viewMoreBtn();
      assert.equal(detailsTab.viewMoreText, 't:fs.common.view_more:()');
    });

    test('Should show ticket description attachment preview in attachment widget', async function(assert) {
      assert.expect(4);
      const TICKET_ID = 12;
      stubCurrentAccount({ ...testCurrentAccount, temp_features: ['itsm_sr_item_attachment'], features: ['service_catalog'] });
      const mockTicket = await this.store.findRecord('ticket', TICKET_ID);
      mockTicket.workspaceId = 8;

      // ticket description attachments
      let ticketAttachments = await this.server.createList('attachment', 4, { parent_id: TICKET_ID, attachable_type: 'Helpdesk::Ticket', content_type: 'image/jpeg', has_access: true });
      ticketAttachments = ticketAttachments.map(a => a.toJSON());
      this.store.pushPayload({ attachment: ticketAttachments });
      mockTicket.attachments = this.store.peekAll('attachment').filterBy('parentId', TICKET_ID);
      this.set('model', mockTicket);

      await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);

      // click on ticket description attachment
      const attachmentToBeClicked = `[data-test-id="attached-file"] #attachment-${ticketAttachments[0].id}`;
      assert.dom(attachmentToBeClicked).exists('Ticket description attachment exists');
      await click(attachmentToBeClicked);
      assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Ticket description attachment preview is shown');
      assert.equal(AttachmentsWidget.sidePanelTitle, this.intl.t('fs.common.description'), 'Side panel title should be Description');

      // close preview
      await AttachmentsWidget.clickAttachmentPreviewCloseButton();
      assert.notOk(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is closed');
    });

    test('Should show requested item attachment preview in attachment widget', async function(assert) {
      assert.expect(4);
      const TICKET_ID = 12;
      stubCurrentAccount({ ...testCurrentAccount, features: ['service_catalog'].concat(testCurrentAccount.features), temp_features: ['itsm_sr_item_attachment'] });
      const mockTicket = await this.store.findRecord('ticket', TICKET_ID);
      mockTicket.workspaceId = 8;

      // requested item attachments
      this.server.loadFixtures('requestedItems');
      const reqItems = this.server.db.requestedItems.where({ 'ticket_id': TICKET_ID });
      let requestedItemAttachments = await this.server.createList('attachment', 2, { parent_id: reqItems[0].id, attachable_type: 'Catalog::RequestedItem', content_type: 'image/jpeg' });
      requestedItemAttachments = requestedItemAttachments.map(a => ({ ...a.toJSON(), id: +a.id }));
      this.server.get('/api/_/tickets/:srId/requested_items/:id', async (schema, request) => {
      const reqItem = schema.db.requestedItems.find(request.params.id);
      reqItem.attachments = requestedItemAttachments;
      return { requested_item: reqItem };
      });

      this.set('model', mockTicket);
      await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);

      // click on requested item attachment
      const attachmentToBeClicked = `[data-test-id="attached-file"] #attachment-${requestedItemAttachments[0].id}`;
      assert.dom(attachmentToBeClicked).exists('Requested item attachment exists');
      await click(attachmentToBeClicked);
      assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Requested item attachment preview is shown');
      assert.equal(AttachmentsWidget.sidePanelTitle, this.intl.t('fs.common.requested_item'), 'Side panel title should be Requested item');

      // close preview
      await AttachmentsWidget.clickAttachmentPreviewCloseButton();
      assert.notOk(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is closed');
    });

    test('Should show conversation attachment preview in attachment widget', async function(assert) {
      assert.expect(4);
      const TICKET_ID = 12;
      stubCurrentAccount({ ...testCurrentAccount, temp_features: ['itsm_sr_item_attachment'], features: ['service_catalog'] });
      const mockTicket = await this.store.findRecord('ticket', TICKET_ID);
      mockTicket.workspaceId = 8;

      // conversation attachments
      this.server.loadFixtures('conversations');
      const conversations = this.server.db.conversations.update({ 'ticket_id': TICKET_ID });
      let conversationAttachments = this.server.createList('attachment', 2, { parent_id: conversations[0].id, attachable_type: 'Helpdesk::Note', content_type: 'image/jpeg' });
      conversationAttachments = conversationAttachments.map(a => a.toJSON());
      this.server.get('/api/_/tickets/:id/conversations', () => {
      conversations[0].attachments = conversationAttachments;
      return { conversations: conversations.slice(0, 3), "meta": { "count": conversations.length } };
      });

      this.store.pushPayload({ attachment: conversationAttachments });
      this.set('model', mockTicket);
      await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);

      // click on conversation attachment
      const attachmentToBeClicked = `[data-test-id="attached-file"] #attachment-${conversationAttachments[0].id}`;
      assert.dom(attachmentToBeClicked).exists('Conversation attachment exists');
      await click(attachmentToBeClicked);
      assert.ok(AttachmentsWidget.isPreviewContainerVisible, 'Conversation attachment preview is shown');
      assert.equal(AttachmentsWidget.sidePanelTitle, this.intl.t('fs.tickets.conversations.title'), 'Side panel title should be Conversation');

      // close preview
      await AttachmentsWidget.clickAttachmentPreviewCloseButton();
      assert.notOk(AttachmentsWidget.isPreviewContainerVisible, 'Attachment preview is closed');
    });

    test('Should show alerts list when itom_dis_alert_inc feature is enabled', async function(assert) {
      const TICKET_ID = 375;
      stubCurrentAccount({
        ...testCurrentAccount,
        features: ['alert_management'],
        temp_features: ['itom_dis_alert_inc']
      });

      // Mock shareableEntity service to return false for isSharedWithoutModuleAccess
      const shareableEntityService = this.owner.lookup('service:shareable-entity');
      shareableEntityService.isSharedWithoutModuleAccess = () => false;

      const mockTicket = await this.store.findRecord('ticket', TICKET_ID);

      // Create mock alerts associated with the ticket
      this.server.createList('alert', 2, { ticketId: TICKET_ID });

      this.set('model', mockTicket);
      await render(hbs`<ModuleTickets::Details::DetailsTabContent @model={{this.model}} @updateAttachmentListState={{this.updateAttachmentListState}} />`);

      assert.dom('[class*="alerts-container"], [class*="associated_alerts-container"]').exists('Alerts section is rendered when itom_dis_alert_inc is enabled');
    });
});
