# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen do
  include Catalog::ItemHelper
  include TicketHelper
  FIELD_TYPES = [:custom_text, :custom_dropdown, :custom_big_number, :custom_decimal, :custom_paragraph, :custom_date_time, :custom_checkbox]

  before { @agent.make_current }
  before_all do
    @account = @account.make_current
    @agent.make_current
    @category = create_service_category
    @item = create_catalog_item_with_custom_fields
  end

  def create_catalog_item_with_custom_fields
    item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = FIELD_TYPES.map { |type| get_field({type: type, label: Faker::Name.first_name }) }
    item_fields << get_field({type: :custom_date_time, date_only: true, label: Faker::Name.first_name })
    item.fields = item_fields
    item.save
    item
  end

  # rubocop:disable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength
  def request_params
    {
    "app_users": [
      {
        "role": 2,
        "user_id": 3,
        "profile": {
          "is_oauth_done": 1,
          "bot": false,
          "profile_id": 84213,
          "name": "Sivakumar Arumugam",
          "is_bot": false,
          "profile_unique_id": "#{@agent.email}",
          "external_user_id": "U025UUP1G9J"
        }
      }
    ],
    "client": {
      "channel_unique_id": "T01E2HECPHA",
      "account_id": "#{@account.id}",
      "account_domain": "suryabot-jun-3-prestaging.freshmrr.com",
      "account_cname": "",
      "org_id": 320442483083144950,
      "name": "fs-bifrost-test",
      "owner_application_id": 3,
      "channel_id": 1569,
      "application_id": 15
    },
    "action_block": {
      "payload_type": "view_submission",
      "payload": {
        "view": {
          "submit": {
            "emoji": true,
            "text": "Continue",
            "type": "plain_text"
          },
          "blocks": [
            {
              "blockId": "UQx",
              "type": "divider"
            },
            {
              "blockId": "Tss",
              "text": {
                "text": "*Book Accommodation*\n\n Request to book accommodation",
                "type": "mrkdwn",
                "verbatim": false
              },
              "type": "section",
              "fields": nil,
              "accessory": {
                "imageWidth": nil,
                "altText": "Book Accommodation",
                "imageUrl": "https://assets1.freshgenie.com/assets/cdn-ignored/sprites/service-catalog/book-accommodation-new-74208384f8865c746a7fc3dc6209d84cb5522dbb94ad9dc5945aacda3657e284.png",
                "imageBytes": nil,
                "type": "image",
                "fallback": nil,
                "imageHeight": nil
              }
            }
          ],
          "externalId": "",
          "type": "modal",
          "title": {
            "emoji": true,
            "text": "Place Request",
            "type": "plain_text"
          },
          "clearOnClose": false,
          "previousViewId": nil,
          "appInstalledTeamId": "T01E2HECPHA",
          "rootViewId": "V025WPZGBJA",
          "submitDisabled": nil,
          "privateMetadata": "{\"display_id\":#{@item.display_id},\"parent_thread_id\":\"993223\",\"group_id\":\"11223\",\"trace_id\":\"wwwwwxxxx\",\"response_url\":\"https://hooks.slack.com/actions/T01E2HECPHA/2230263440320/x0SvuRBEr5CUcsYByJEwTPOA\"}",
          "callbackId": "{\"action_id\":\"FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE\"}",
          "teamId": "T01E2HECPHA",
          "appId": "A0147QT6QJ0",
          "notifyOnClose": false,
          "id": "V025WPZGBJA",
          "state": {
            "values": {}
          },
          "botId": "B024KKAC20Y",
          "close": {
            "emoji": true,
            "text": "Cancel",
            "type": "plain_text"
          },
          "hash": "1624548409.3vNrr8TI"
        },
        "apiAppId": "A0147QT6QJ0",
        "enterprise": nil,
        "triggerId": "2220219392113.1478592431588.4344a1a7cf3191bf6a6b5732dcefe378",
        "enterpriseInstall": false,
        "team": {
          "domain": "fs-bifrost-test",
          "id": "T01E2HECPHA",
          "enterpriseId": nil,
          "enterpriseName": nil
        },
        "type": "view_submission",
        "responseUrls": nil,
        "user": {
          "teamId": "T01E2HECPHA",
          "name": "sivakumar.arumugam",
          "id": "U025UUP1G9J",
          "username": "sivakumar.arumugam"
        },
        "cleared": false,
        "token": "dummy"
      },
      "action_id": "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE",
      "scope": "DM"
    },
    "channel_type": "SLACK",
    "request_id": "80cd4a1c-d490-4855-98f2-0d760cece691",
    "version": "channel",
    "id": "slack"
  }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength

  def request_params_with_feedback_payload(freddy_feedback: 'place_request_partial_form')
    {
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "#{@agent.email}",
            "external_user_id": 'U025UUP1G9J'
          }
        }
      ],
      "action_block": {
        "payload": {
          "view": {
            "privateMetadata": "{\"display_id\":1,\"parent_thread_id\":\"993223\",\"freddy_feedback\": \"#{freddy_feedback}\",\"conversation_id\":\"1234\",\"message_id\":\"5678\",\"trace_id\":\"12345\",\"response_url\":\"https://hooks.slack.com/actions/T01E2HECPHA/2230263440320/x0SvuRBEr5CUcsYByJEwTPOA\"}"
          }
        },
        "action_id": 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE',
        "scope": 'DM'
      },
      "channel_type": 'SLACK',
      "request_id": '80cd4a1c-d490-4855-98f2-0d760cece691',
      "version": 'channel',
      "id": 'slack'
    }.with_indifferent_access
  end

  context 'when CONTINUE button is clicked in slack modal to place service request' do
    context 'when item is present and visible to user' do
      it 'returns service request form' do
        response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params).call
        expect(response.keys).to match_array([:type, :user_id, :user_id_type, :view])
        expect(response[:view].keys).to match_array(%w(type callback_id private_metadata submit close title blocks))
      end
    end

    context 'sends feedback to freddy' do
      it 'when item is complex, sends complex item feedback' do
        @agent.make_current
        expected_feedback_payload = {trace_id: '5678', property: 'browse_service_catalog_clicked', params: { conversation_id: '1234', event_source: 'freshchannels::slack' } }
        expect(ServiceBot::Freddy::Feedback).to receive(:new).with(expected_feedback_payload).and_return(double('Feedback', call: 'success'))
        allow(ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal).to receive(:new).with(params: request_params_with_feedback_payload(freddy_feedback: 'browse_service_catalog_clicked')).and_return(double('Modal', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params_with_feedback_payload(freddy_feedback: 'browse_service_catalog_clicked')).call
      end

      it 'when item is not complex, sends partial form feedback' do
        @agent.make_current
        expected_feedback_payload = {trace_id: '5678', property: 'place_request_partial_form', params: { conversation_id: '1234', event_source: 'freshchannels::slack' } }
        expect(ServiceBot::Freddy::Feedback).to receive(:new).with(expected_feedback_payload).and_return(double('Feedback', call: 'success'))
        allow(ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal).to receive(:new).with(params: request_params_with_feedback_payload).and_return(double('Modal', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params_with_feedback_payload).call
      end
    end

    context 'when freddy_feedback is not present in the payload' do
      it 'feedback is not sent to freddy' do
        @agent.make_current
        expect(ServiceBot::Freddy::Feedback).not_to receive(:new)
        allow(ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal).to receive(:new).with(params: request_params).and_return(double('Modal', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params).call
      end
    end

    context 'when item is not present' do
      it 'renders item not found view' do
        @item.display_id = -1
        item_not_found_view = {type: 'VIEW_UPDATE', view: {'type' => 'modal', 'title' => {'type' => 'plain_text', 'text' => 'Requested Items', 'emoji' => true}, 'close' => {'type' => 'plain_text', 'text' => 'Close', 'emoji' => true}, 'blocks' => [{'type' => 'section', 'text' => {'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.item_not_found')}}]}}
        response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params).call
        expect(response).to eq(item_not_found_view)
      end
    end
  end

  context 'when scope is GROUP' do
    it 'returns channel context with group id and parent_thread_id' do
      request_params['action_block']['scope'] = 'GROUP'
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params)
      expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal.new(params: request_params).send(:channel_context)).eql?({'group_id' => '11223', 'parent_thread_id' => '993223'})
      response.call
    end
  end

  context 'when scope is DM' do
    it 'returns empty channel context' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params)
      expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::OpenModal.new(params: request_params).send(:channel_context)).eql?({})
      response.call
    end
  end

  it 'returns a response with a title containing the item name' do
    response = described_class.new(params: request_params).call
    expect(response[:view]['title']['text']).to include(@item.name.truncate(20))
  end

  context 'when ticket already exists for the thread' do
    it 'returns ticket exists for thread view' do
      @agent.make_current
      ticket = create_ticket({ status: 2, requester_id: User.current.id, display_id: 6555 })
      ServicebotThread.create(user: @agent, threadable: ticket, thread_id: '1721109322.896789', channel: :slack, scope: 'dm_scope')
      request_params = { 'app_users' => [{ 'role' => 1, 'user_id' => 7839866231327382977, 'profile' => { 'is_oauth_done' => 1, 'app_version' => '4', 'timezone' => 'Asia/Kolkata', 'bot' => false, 'profile_id' => 7839866231327382619, 'name' => 'rehaan.​haider12345', 'is_bot' => false, 'profile_unique_id' => User.current.email, 'external_user_id' => 'U062ADFR7DY' }, 'external_user_id' => '7839866231327382977' }], 'app_provider' => { 'provider_unique_id' => 'A01JPL1QGSK', 'latest_version' => { 'scope' => 'channels:history,channels:read,channels:manage,chat:write,commands,groups:history,groups:read,groups:write,links:read,links:write,mpim:read,mpim:history,users:read,users:read.email,im:history,app_mentions:read,files:write', 'user_scope' => 'channels:read,channels:write,chat:write,groups:read,groups:write', 'version' => '3' }, 'client_id' => '[FILTERED]' }, 'client' => { 'channel_unique_id' => 'T0623Q29M0W', 'account_id' => Account.current.id, 'account_domain' => 'share-rehaan-new-latest2.freshttl.com', 'account_cname' => '', 'app_version' => '4', 'org_id' => 695905143292294504, 'name' => 'share ws rehaan', 'owner_application_id' => 3, 'application_id' => 3, 'channel_id' => 7839866231326617364 }, 'action_block' => { 'payload_type' => 'block_actions', 'payload' => { 'container' => { 'ephemeral' => false, 'attachmentId' => nil, 'text' => nil, 'type' => 'message', 'messageTs' => '1721109334.640729', 'app_unfurl' => false, 'channelId' => 'D062AAVA76X' }, 'apiAppId' => 'A01JPL1QGSK', 'enterprise' => nil, 'triggerId' => '7436911350068.6071818327030.38d3842f978884eca400b1dc3e39ec78', 'channel' => { 'name' => 'directmessage', 'id' => 'D062AAVA76X' }, 'team' => { 'domain' => 'sharewsrehaan', 'id' => 'T0623Q29M0W', 'enterpriseId' => nil, 'enterpriseName' => nil }, 'type' => 'block_actions', 'message' => { 'itemType' => nil, 'attachments' => nil, 'unfurlLinks' => false, 'replyUsersCount' => nil, 'hidden' => false, 'upload' => false, 'purpose' => nil, 'channel' => nil, 'replyUsers' => nil, 'type' => 'message', 'displayAsBot' => false, 'lastRead' => nil, 'subscribed' => false, 'file' => nil, 'starred' => false, 'subtype' => nil, 'clientMsgId' => nil, 'threadBroadcast' => false, 'intro' => false, 'pinnedTo' => nil, 'root' => nil, 'latestReply' => nil, 'inviter' => nil, 'text' => 'Sure, I can help you with your request. I just need a few details to take it forward. Place Request button', 'botId' => 'B0627FY2PAR', 'locked' => false, 'wibblr' => false, 'unfurlMedia' => false, 'item' => nil, 'edited' => nil, 'blocks' => [{ 'blockId' => 'laVwd', 'text' => { 'text' => 'Sure, I can help you with your request. I just need a few details to take it forward.', 'type' => 'mrkdwn', 'verbatim' => false }, 'type' => 'section', 'fields' => nil, 'accessory' => nil }, { 'blockId' => 'En0l+', 'elements' => [{ 'confirm' => nil, 'actionId' => 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE', 'style' => nil, 'text' => { 'emoji' => true, 'text' => 'Place Request', 'type' => 'plain_text' }, 'type' => 'button', 'value' => '{"display_id":20,"field_value_map":{},"group_id":null,"parent_thread_id":"1721109322.896789"}', 'url' => nil }], 'type' => 'actions' }], 'parentUserId' => 'U062ADFR7DY', 'team' => 'T0623Q29M0W', 'xfiles' => nil, 'icons' => nil, 'botLink' => nil, 'replyCount' => nil, 'replies' => nil, 'files' => nil, 'topic' => nil, 'reactions' => nil, 'botProfile' => nil, 'comment' => nil, 'threadTs' => '1721109322.896789', 'user' => 'U062CSUQNCU', 'username' => nil, 'ts' => '1721109334.640729' }, 'token' => 'WdsoyWHXhBMXh99Lgx3fA31E', 'responseUrl' => 'https://hooks.slack.com/actions/T0623Q29M0W/7419870426071/jZitTLEhfkpHWntOTPaDqyUg', 'view' => nil, 'enterpriseInstall' => false, 'state' => { 'values' => {} }, 'user' => { 'teamId' => 'T0623Q29M0W', 'name' => 'rehaan.haider', 'id' => 'U062ADFR7DY', 'username' => 'rehaan.haider' }, 'actions' => [{ 'initialOption' => nil, 'initialConversations' => nil, 'selectedChannel' => nil, 'type' => 'button', 'selectedDate' => nil, 'selectedConversations' => nil, 'initialChannel' => nil, 'selectedConversation' => nil, 'selectedOptions' => nil, 'text' => { 'emoji' => true, 'text' => 'Place Request', 'type' => 'plain_text' }, 'placeholder' => nil, 'value' => '{"display_id":20,"field_value_map":{},"group_id":null,"parent_thread_id":"1721109322.896789"}', 'actionTs' => '1721193521.858704', 'selectedTime' => nil, 'minQueryLength' => nil, 'selectedUsers' => nil, 'initialConversation' => nil, 'selectedChannels' => nil, 'selectedUser' => nil, 'initialUser' => nil, 'selectedOption' => nil, 'url' => nil, 'initialDate' => nil, 'initialUsers' => nil, 'blockId' => 'En0l+', 'confirm' => nil, 'initialTime' => nil, 'initialChannels' => nil, 'initialOptions' => nil, 'actionId' => 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE' }] }, 'action_id' => 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_OPEN_IN_DM_CONTINUE', 'scope' => 'DM' }, 'channel_type' => 'SLACK', 'request_id' => '4f457fd9-2aab-44eb-9f78-e0f9c6be0b1c', 'version' => 'channel', 'id' => 'slack' }.with_indifferent_access
      ticket_exists_for_thread_view = { type: 'VIEW_UPDATE', view: { 'type' => 'modal', 'title' => { 'type' => 'plain_text', 'text' => 'Create Ticket', 'emoji' => true }, 'close' => { 'type' => 'plain_text', 'text' => 'Close', 'emoji' => true }, 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => I18n.t('answer_bot.templates.ticket_thread_exists', ticket_url: "<#{ServiceBot::Slack::DeepLinkUrlHelper.tab_url('home')}|#{ServicebotThread.find_by(thread_id: '1721109322.896789').threadable.human_display_id}>") } }] } }
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalOpen.new(params: request_params).call
      expect(response).to eq(ticket_exists_for_thread_view)
    end
  end
end
