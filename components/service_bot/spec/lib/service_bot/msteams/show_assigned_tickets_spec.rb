# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Msteams::ShowAssignedTickets do
  include TicketHelper

  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
  end

  def expected_payload(ticket)
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "ADAPTIVE_CARD", "card_info" => {"type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => {"width" => "Full"}, "body" => [{"type" => "Container", "items" => [{"type" => "TextBlock", "text" => "Sure! Here are tickets assigned to you", "wrap" => true, "horizontalAlignment" => "left", "weight" => "Bolder", "spacing" => "None"}], "style" => "emphasis", "bleed" => true}, {"type" => "Container", "spacing" => "ExtraLarge", "id" => "container_0", "isVisible" => true, "separator" => false, "items" => [{"type" => "Container", "horizontalAlignment" => "Left", "items" => [{"type" => "ColumnSet", "columns" => [{"type" => "Column", "width" => 8, "items" => [{"type" => "Image", "url" => "https://localhost.freshgenie.com/images/virtual-agent/tickets.png", "altText" => "Ticket", "size" => "Small", "horizontalAlignment" => "Center"}]}, {"type" => "Column", "width" => 92, "items" => [{"type" => "TextBlock", "text" => "#{ticket.human_display_id}", "size" => "Medium", "weight" => "Bolder"}, {"type" => "TextBlock", "text" => "#{ticket.subject}", "maxLines" => 3, "wrap" => true, "spacing" => "None"}], "verticalContentAlignment" => "Center"}]}], "selectAction" => {"type" => "Action.Submit", "style" => "default", "data" => {"msteams" => {"type" => "messageBack", "displayText" => "##{ticket.human_display_id}"}, "event_type" => nil  , "action_id" => "FS_SERVICE_BOT_MSTEAMS_FETCH_TICKET_IN_DM", "query_text" => "##{ticket.human_display_id}"}}}]}]}}}, realm: "ms_teams", user_email: User.current.email, act_as: "bot"}
  end

  def expected_error_payload(message)
    {is_markdown: true, body: {"MS_TEAMS" => {"type" => "MESSAGE", "text" => "#{message}"}}, realm: "ms_teams", user_email: User.current.email, act_as: "bot"}
  end

  def params
    { product: "freshservice", advice_callback_url: "https://acmecorp.freshttl.com/answer_bot/freddy/intent", account_id: Account.current.id, group_id: "4", query_text: "my tickets", query_text_locale: "en", intent_preferences: { smalltalk_enabled: true, nlu_enabled: true, solution_articles_enabled: true, solution_articles_include_private: true, solution_articles_size: 10, service_items_enabled: true, service_items_include_private: true, service_items_size: 10, static_actions_enabled: true, static_action_classes: ["fservice_requester_actions"], canned_responses_enabled: false, include_solution_article_description: true, include_service_item_description: true, hybrid_response_enabled: true, hybrid_response_size: 10, chatgpt_enabled: false }, conversation_id: "2f0991c9-6e25-4783-b431-a8399f29650c", message_id: "bca9cafa-914b-401b-aa41-66614e406e31", channel_type: "chat", channel_product: "ms_teams", channel_context: { user_email: User.current.email, account_id: Account.current.id, portal_id: 4, fs_request_id: "147f7292-0874-4e39-9ecf-fdc94703aa52", user_id: 26586, channel_params: { appUser: { role: 2, externalUserId: "7839866231327299704", profile: { profileUniqueId: User.current.email } }, metadata: { requestTag: "d68b06ae-531c-4b34-a078-6cf27fa26216" }, requestId: "d68b06ae-531c-4b34-a078-6cf27fa26216", conversationId: 7839866231326589000, client: { accountId: "940000002", accountDomain: "acmecorp.freshttl.com", channelUniqueId: "abe92291-f109-4e88-9d54-2259bb87bd6c", applicationId: "3", channelId: "7839866231326603002" }, channelType: "MS_TEAMS", event: "MESSAGE_RECEIVED", receivedAt: 1684224119597, version: "1.0.0", subdomain: "channel-us", format: "json", controller: "answer_bot/channel", action: "message" }, intent_preferences: { solution_articles_enabled: true, service_items_enabled: true } }, responses: [{ message_id: "9ee07dd5-c8a0-45d0-b12e-2b9a6a3474e5", trace_id: "cb45cecb-16b9-46e9-95a0-05330b16621c", intent_type: "static_actions", intent_meta: { action_class: "fservice_requester_actions", action: "show_my_tickets" }, keyword_query: "tickets", nlu_intent: "static_actions" }] }
  end

  def exp_payload
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "sample@5rtlmc.onmicrosoft.com",
            "timezone": "Asia/Calcutta",
            "external_user_id": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "user_id": "7839866231327326745"
        }
      ],
      "client": {
        "account_id": 1,
        "channel_id": "7839866231326607752",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "submit",
        "scope": "personal",
        "action_id": "message",
        "payload": {
          "type": "message",
          "timestamp": "2023-08-18T09:37:14.305Z",
          "localTimestamp": "2023-08-18T09:37:14.305Z",
          "id": "f:c9a07dca-f3e0-a170-74e9-31e1223c2bb5",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1fBMtfded1BEQOhPid_Il7qS-qWC4boSzdDWJwn7ABzdWfx1ekZVoMGzjbk9l3twYfy7gUoV88lM-wGsFM_DOFA",
            "name": "sample",
            "aadObjectId": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "a:194jf_8YMoySUrGYQ5vRjuQ4JnNzjaww5bmfzr55v2aSIITcqVcacYw2xnTm5MCCOxPyIjvlsZjhpieQkiWPXnsI-kPPI4PbchtyJFXQ8okorOpGLwQ2ddmG-FbgxEteQ"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-AU",
              "country": "AU",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "tenant": {
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "message"
            },
            "legacy": {
              "replyToId": "1:1U7luziuakECwq_XI4avp2xKSkceuhC7sC789TRCzGFI"
            }
          },
          "replyToId": "1692351426922",
          "value": {
            "event_type": "message_received",
            "action_id": "FS_SERVICE_BOT_MSTEAMS_AGENT_SHOW_ASSIGNED_TICKETS_IN_DM",
            "status": "open"
          },
          "locale": "en-AU",
          "localTimezone": "Asia/Calcutta",
          "product": "FRESHSERVICE",
          "isAction": true,
          "rawTimestamp": "2023-08-18T09:37:14.305Z",
          "rawLocalTimestamp": "2023-08-18T15:07:14.305+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1692351435039,
      "request_id": "d0b0b3c0-3daa-11ee-8007-832b67f64713",
      "version": "channel",
      "id": "msteams"
    }
  end

  context 'call' do
    context 'when user has access and assigned tickets' do
      it 'post assigned tickets to channel' do
        @agent.make_current
        @account.tickets.destroy_all
        allow_any_instance_of(User).to receive(:manage_tickets).and_return(true)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
        assigned_ticket = create_ticket(ticket_type: 'Service Request', responder_id: @agent.id, status: 2, requester_id: add_new_user(@account, { active: true }).id)
        assigned_tickets = obj.new(params: exp_payload, status: :open, scope: :unresolved)
        payload = assigned_tickets.send(:payload)
        expect(payload).to eq(expected_payload(assigned_ticket))
        assigned_tickets.call
      end
    end

    context 'when user does not have access' do
      it 'post not access error card to channel' do
        @agent.make_current
        @account.tickets.destroy_all
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        assigned_tickets = obj.new(params: params, status: :open, scope: :unresolved)
        error_payload = assigned_tickets.send(:error_payload)
        expect(error_payload).to eq(expected_error_payload(I18n.t('answer_bot.do_not_have_privilege')))
        assigned_tickets.call
      end
    end

    context 'when user does not have assigned tickets' do
      it 'post no assigned tickets card to channel' do
        @agent.make_current
        @account.tickets.destroy_all
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once

        assigned_tickets = obj.new(params: exp_payload, status: :open, scope: :unresolved)
        error_payload = assigned_tickets.send(:error_payload)
        expect(error_payload).to eq(expected_error_payload(I18n.t('answer_bot.no_ticket_to_list')))
        assigned_tickets.call
      end
    end
  end
end
