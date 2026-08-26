# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit, type: :controller do
  include TicketHelper

  def payload(ticket, private_metadata_overrides = {})
    default_metadata = {
      'display_id' => 43,
      'parent_thread_id' => '1624864752.013000',
      'group_id' => 1416,
      'trace_id' => 'ca3b43d2-cebd-48fe-adf8-ef2e67520ea3',
      'response_url' => 'https://hooks.slack.com/actions/T01E2HECPHA/2230263440320/x0SvuRBEr5CUcsYByJEwTPOA'
    }
    metadata = default_metadata.merge(private_metadata_overrides)

    { 'app_users': [{ 'role': 2, 'user_id': 3, 'profile': { 'is_oauth_done': 1, 'bot': false, 'profile_id': 3, 'name': 'Sivakumar Arumugam', 'is_bot': false, 'profile_unique_id': 'sample@freshservice.com', 'external_user_id': 'U025UUP1G9J' } }], 'client': { 'channel_unique_id': 'T01E2HECPHA', 'account_id': 1, 'account_domain': 'suryabot-jun-3-prestaging.freshmrr.com', 'account_cname': '', 'org_id': 320442483083144950, 'name': 'fs-bifrost-test', 'owner_application_id': 3, 'channel_id': 1569, 'application_id': 15 }, 'action_block': { 'payload_type': 'view_submission', 'payload': { 'view': { 'submit': { 'emoji': true, 'text': 'Submit', 'type': 'plain_text' }, 'blocks': [], 'externalId': '', 'privateMetadata': metadata.to_json, 'type': 'modal', 'title': { 'emoji': true, 'text': 'Place Request', 'type': 'plain_text' }, 'clearOnClose': false, 'previousViewId': nil, 'appInstalledTeamId': 'T01E2HECPHA', 'rootViewId': 'V0265BEK8MC', 'submitDisabled': nil, 'callbackId': '{"action_id":"FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT"}', 'teamId': 'T01E2HECPHA', 'appId': 'A0147QT6QJ0', 'notifyOnClose': false, 'id': 'V0265BEK8MC', 'state': {}, 'botId': 'B024KKAC20Y', 'close': { 'emoji': true, 'text': 'Cancel', 'type': 'plain_text' }, 'hash': '1624864850.wtLRwtVe' }, 'apiAppId': 'A0147QT6QJ0', 'enterprise': nil, 'triggerId': '2228795634785.1478592431588.df27ed1d2b7f499e359f55eaa649f81d', 'enterpriseInstall': false, 'team': { 'domain': 'fs-bifrost-test', 'id': 'T01E2HECPHA', 'enterpriseId': nil, 'enterpriseName': nil }, 'type': 'view_submission', 'responseUrls': nil, 'user': { 'teamId': 'T01E2HECPHA', 'name': 'sivakumar.arumugam', 'id': 'U025UUP1G9J', 'username': 'sivakumar.arumugam' }, 'cleared': false, 'token': 'dummy' }, 'action_id': 'FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_GROUP_SUBMIT', 'scope': 'GROUP' }, 'channel_type': 'SLACK', 'request_id': '0428f1f8-f619-4e65-962f-e5b6cc1fbeb3', 'version': 'channel', 'id': 'slack', 'format': 'json', 'controller': 'channel/service_bot/experience', 'action': 'create', 'experience': { 'app_users': [{ 'role': 2, 'user_id': 3, 'profile': { 'is_oauth_done': 1, 'bot': false, 'profile_id': 3, 'name': 'Sivakumar Arumugam', 'is_bot': false, 'profile_unique_id': 'sample@freshservice.com', 'external_user_id': 'U025UUP1G9J' } }], 'client': { 'channel_unique_id': 'T01E2HECPHA', 'account_id': 1, 'account_domain': 'suryabot-jun-3-prestaging.freshmrr.com', 'account_cname': '', 'org_id': 320442483083144950, 'name': 'fs-bifrost-test', 'owner_application_id': 3, 'channel_id': 1569, 'application_id': 15 }, 'action_block': {}, 'channel_type': 'SLACK', 'request_id': '0428f1f8-f619-4e65-962f-e5b6cc1fbeb3', 'version': 'channel', 'id': 'slack' }, 'ticket_url': 'https://localhost.freshservice-dev.com/support/tickets/321?trace_id=ca3b43d2-cebd-48fe-adf8-ef2e67520ea3', 'ticket_id': ticket.display_id, 'user_email': @agent[:email] }
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators

  def ticket_confirmation_message_view
    { is_markdown: false, body: { 'SLACK' => { 'text' => "*Sivakumar Arumugam* raised a ticket for this request. Here's the <https://localhost.freshservice-dev.com/support/tickets/321?trace_id=ca3b43d2-cebd-48fe-adf8-ef2e67520ea3|ticket> for reference. \n<MENTION_BOT> will keep you posted of all the updates :slightly_smiling_face:", 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => "*Sivakumar Arumugam* raised a ticket for this request. Here's the <https://localhost.freshservice-dev.com/support/tickets/321?trace_id=ca3b43d2-cebd-48fe-adf8-ef2e67520ea3|ticket> for reference. \n<MENTION_BOT> will keep you posted of all the updates :slightly_smiling_face:" } }] } }, realm: 'slack', realm_thread_id: '1624864752.013000', realm_workspace_id: 'T01E2HECPHA', group_id: 1416 }
  end

  before do
    # Default mocks for most tests
    allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
    servicebot_thread = double('ServicebotThread', meta: {}, update!: true)
    non_auto_ticket_relation = double('non_auto_ticket_relation')
    allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
    allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
    allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
    allow(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).and_return(double('Notification', call: 'success'))
  end

  describe '#call' do
    it 'Calls hooks api and post message api' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
      go_to_app_payload = { is_markdown: false, visible_to: User.current.email, body: { 'SLACK' => { 'blocks' => [{ 'type' => 'section', 'text' => { 'type' => 'mrkdwn', 'text' => "Here is the ticket for your reference - <https://localhost.freshgenie.com/support/tickets/#{ticket.display_id}| [#{ticket.human_display_id}]> \n\n You can go to the servicebot app to see the details." } }, { 'type' => 'actions', 'elements' => [{ 'type' => 'button', 'text' => { 'type' => 'plain_text', 'emoji' => true, 'text' => 'Go to app' }, 'url' => 'slack://app?&id=A01C7D95XFY&tab=messages' }] }] } }, realm: 'slack', realm_thread_id: '1624864752.013000', realm_workspace_id: 'T01E2HECPHA', reference_id: nil, group_id: 1416 }
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_payload).once
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end

    it 'posts ticket creation card in DM, ticket creation confirmation message in Group, go to app button successfully to channels' do
        Sidekiq::Testing.inline! do
            ticket = build_ticket(display_id: 1)
            allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: {}))
            save_count = 0
            allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) do
              save_count = save_count + 1
            end
            ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
            expect(save_count).to eq(3)
          end
      end
  end

  context 'when multi_turn_support_enabled is enabled' do
    before do
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
    end

    it 'posts conversational ticket creation message in channel' do
      @agent.make_current
      ticket = build_ticket(display_id: 1, subject: "What's wrong with my example?")
      expect(ServiceBot::Actions::PostMessage).to receive(:new).twice.with(payload: anything).and_return(double('PostMessage', call: 'success'))
      instance = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
      instance.call
      confirmation_payload = instance.send(:confirmation_payload_group)

      # Verify payload structure
      expect(confirmation_payload[:is_markdown]).to eq(false)
      expect(confirmation_payload[:realm]).to eq('slack')
      expect(confirmation_payload[:realm_thread_id]).to eq('1624864752.013000')
      expect(confirmation_payload[:realm_workspace_id]).to eq('T01E2HECPHA')
      expect(confirmation_payload[:group_id]).to eq(1416)
      expect(confirmation_payload[:body]['SLACK']['text']).to include('A ticket has been created')
      expect(confirmation_payload[:body]['SLACK']['text']).to include(ticket.human_display_id)
    end

    it 'posts ticket created confirmation message in group' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:post_ticket_created_confirmation_message_in_group).and_call_original
      expect(ServiceBot::Actions::PostMessage).to receive(:new).twice.and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end

    it 'posts ticket confirmation card in DM' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:post_ticket_confirmation_card_in_dm).and_call_original
      expect(ServiceBot::Actions::PostMessage).to receive(:new).twice.and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end

    it 'does not post go to app button in group' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      expect(SidekiqWorker).not_to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, anything)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end
  end

  context 'when multi_turn_support_enabled is disabled' do
    before do
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(false)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
    end

    it 'posts ticket created confirmation message in DM' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      expect(ServiceBot::Actions::ConfirmationMessage).to receive(:new).and_return(double('ConfirmationMessage', call: 'success'))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end

    it 'posts ticket created confirmation message in group' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:post_ticket_created_confirmation_message_in_group).and_call_original
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end

    it 'posts go to app button in group' do
      @agent.make_current
      ticket = build_ticket(display_id: 1)
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: anything)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end
  end

  describe '#save_thread_id' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end

    it 'saves DM thread id' do
      ticket = build_ticket(display_id: 1)
      expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).with(
        params: { "channel_type": 'SLACK', "item": { "ext_ch_msg_id": '1624864752.013000', "reference_id": anything } }
      ).and_return(double('Notification', call: 'success'))
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end

    it 'saves slack meta info' do
      ticket = build_ticket(display_id: 1)
      servicebot_thread = double('ServicebotThread', meta: {})
      expect(servicebot_thread).to receive(:update!).at_least(:once)
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
    end
  end

  describe '#scope' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end

    context 'when channel_dm_condition? is true' do
      it 'returns dm as scope' do
        ticket = build_ticket(display_id: 1)
        metadata_overrides = {
          'ext_parent_channel_id' => 'C01E2HECPHA',
          'ext_channel_id' => 'C01E2DIFFERENT'
        }
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides))
        expect(obj.send(:scope)).to eq('dm')
      end
    end

    context 'when channel_dm_condition? is false' do
      it 'returns group as scope when ext_parent_channel_id is not present' do
        ticket = build_ticket(display_id: 1)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope)).to eq('group')
      end

      it 'returns group as scope when ext_parent_channel_id equals ext_channel_id' do
        ticket = build_ticket(display_id: 1)
        metadata_overrides = {
          'ext_parent_channel_id' => 'C01E2HECPHA',
          'ext_channel_id' => 'C01E2HECPHA'
        }
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides))
        expect(obj.send(:scope)).to eq('group')
      end
    end
  end

  context 'context switch flow' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end

    context 'when mee_slack_reactions_write? is true and scope_switch_data is present' do
      let(:scope_switch_data) do
        { group_id: 123, group_thread_id: '1234567890.123456', ext_parent_channel_id: 'C01E2HECPHA' }
      end

      before do
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return(scope_switch_data.to_json)
        allow(BaseRedis).to receive(:remove_key)
        servicebot_thread = double('ServicebotThread', meta: {}, update!: true)
        non_auto_ticket_relation = double('non_auto_ticket_relation')
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
        allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
        allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double('SlackEmojiHelper', call: 'success'))
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:workspace_id).and_return('T01E2HECPHA')
      end

      it 'calls handle_context_switch_flow' do
        ticket = build_ticket(display_id: 1)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:handle_context_switch_flow).and_call_original
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
      end

      it 'saves channel thread info' do
        ticket = build_ticket(display_id: 1)
        servicebot_thread = double('ServicebotThread', meta: {})
        expect(servicebot_thread).to receive(:update!).at_least(:once)
        non_auto_ticket_relation = double('non_auto_ticket_relation')
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
        allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
        allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
      end

      it 'picks the non auto ticket' do
        ticket1 = create_ticket({ status: 2, requester_id: @agent.id })
        ticket2 = create_ticket({ status: 2, requester_id: @agent.id })
        auto_thread = ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket1,
          thread_id: '1624864752.013000',
          channel: :slack,
          scope: :group_scope,
          meta: { auto_ticket: true }
        )
        non_auto_thread = ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket2,
          thread_id: '1624864752.013000',
          channel: :slack,
          scope: :group_scope
        )
        allow(ServicebotThread).to receive(:non_auto_ticket).and_call_original
        ticket = build_ticket(display_id: 1)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        result = obj.send(:servicebot_thread)
        expect(ServicebotThread).to have_received(:non_auto_ticket)
        expect(result.id).to eq(non_auto_thread.id)
        expect(result.id).not_to eq(auto_thread.id)
      end

      it 'posts emoji in channel thread' do
        ticket = build_ticket(display_id: 1)
        metadata_overrides = {
          'group_thread_id' => '1234567890.123456',
          'conversation_id' => 'test_conversation_id'
        }
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).with(
          params: hash_including(:slack_channel_id, :parent_thread_id, :workspace_id),
          emoji_name: 'admission_tickets'
        ).and_return(double('SlackEmojiHelper', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides)).call
      end

      it 'removes redis key after processing' do
        ticket = build_ticket(display_id: 1)
        metadata_overrides = { 'conversation_id' => 'test_conversation_id' }
        expect(BaseRedis).to receive(:remove_key)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides)).call
      end

      it 'merges scope switch metadata correctly' do
        ticket = build_ticket(display_id: 1)
        metadata_overrides = {
          'ext_parent_channel_id' => 'C01E2PARENT',
          'ext_channel_id' => 'C01E2PARENT',
          'group_thread_id' => '1234567890.123456',
          'conversation_id' => 'test_conversation_id'
        }
        servicebot_thread = double('ServicebotThread', meta: { existing_key: 'existing_value' })
        expected_meta = {
          existing_key: 'existing_value',
          ext_channel_external_id: 'C01E2PARENT',
          channel_parent_thread_id: '1234567890.123456'
        }
        # The method calls update! twice: once for save_slack_meta_info and once for context switch
        expect(servicebot_thread).to receive(:update!).with(hash_including(:meta)).at_least(:once)
        non_auto_ticket_relation = double('non_auto_ticket_relation')
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
        allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
        allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)

        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides))
        obj.call

        # Verify the method was called with merged metadata
        merged_meta = obj.send(:merge_scope_switch_metadata, { existing_key: 'existing_value' })
        expect(merged_meta).to eq(expected_meta)
      end
    end

    context 'when mee_slack_reactions_write? is false' do
      it 'does not call handle_context_switch_flow' do
        ticket = build_ticket(display_id: 1)
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return({ group_id: 123 }.to_json)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).not_to receive(:handle_context_switch_flow)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
      end
    end

    context 'when scope_switch_data is not present' do
      it 'does not call handle_context_switch_flow' do
        ticket = build_ticket(display_id: 1)
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).not_to receive(:handle_context_switch_flow)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
      end
    end

    context 'when both mee_slack_reactions_write? is false and scope_switch_data is not present' do
      it 'does not call handle_context_switch_flow' do
        ticket = build_ticket(display_id: 1)
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).not_to receive(:handle_context_switch_flow)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket)).call
      end
    end
  end

  context 'scope_switch_data parsing' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
    end

    context 'when raw_value is a valid JSON string' do
      it 'parses and returns the data' do
        ticket = build_ticket(display_id: 1)
        scope_data = { group_id: 123, group_thread_id: '1234567890.123456' }
        allow(BaseRedis).to receive(:get_key).and_return(scope_data.to_json)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope_switch_data)).to eq(scope_data.deep_symbolize_keys)
      end
    end

    context 'when raw_value is not a String' do
      it 'returns nil' do
        ticket = build_ticket(display_id: 1)
        allow(BaseRedis).to receive(:get_key).and_return(12345)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope_switch_data)).to be_nil
      end

      it 'returns nil when raw_value is a hash' do
        ticket = build_ticket(display_id: 1)
        allow(BaseRedis).to receive(:get_key).and_return({ key: 'value' })
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end

    context 'when raw_value is an invalid JSON string' do
      it 'returns nil and logs error for JSON::ParserError' do
        ticket = build_ticket(display_id: 1)
        allow(BaseRedis).to receive(:get_key).and_return('invalid json {')
        expect(Rails.logger).to receive(:error).with(/JSON parse error/)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end

    context 'when JSON parsing raises ArgumentError' do
      it 'returns nil and logs error' do
        ticket = build_ticket(display_id: 1)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        invalid_json = "\xAE\xBA"
        allow(JSON).to receive(:parse).with(invalid_json, symbolize_names: true).and_raise(ArgumentError.new('invalid byte sequence'))
        expect(Rails.logger).to receive(:error).with(/JSON parse error/)
        expect(obj.send(:parse_json_string, invalid_json)).to be_nil
      end
    end

    context 'when raw_value is nil' do
      it 'returns nil' do
        ticket = build_ticket(display_id: 1)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end

    context 'when raw_value is an empty string' do
      it 'returns nil' do
        ticket = build_ticket(display_id: 1)
        allow(BaseRedis).to receive(:get_key).and_return('')
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end
  end

  describe '#emoji_payload' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit).to receive(:workspace_id).and_return('T01E2HECPHA')
    end

    it 'creates correct emoji payload' do
      ticket = build_ticket(display_id: 1)
      metadata_overrides = {
        'ext_parent_channel_id' => 'C01E2PARENT',
        'group_thread_id' => '1234567890.123456'
      }
      obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides))
      expected_payload = {
        "slack_channel_id": 'C01E2PARENT',
        "parent_thread_id": '1234567890.123456',
        "workspace_id": 'T01E2HECPHA'
      }
      expect(obj.send(:emoji_payload)).to eq(expected_payload)
    end
  end

  describe '#reference_id' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end

    it 'generates correct reference id' do
      ticket = build_ticket(display_id: 1)
      metadata_overrides = { 'conversation_id' => 'test_conversation_123' }
      obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides))
      expected_key = Redis::RedisKeys::VA_SCOPE_SWITCH % { account_id: Account.current, conversation_id: 'test_conversation_123' }
      expect(obj.send(:reference_id)).to eq(expected_key)
    end
  end

  describe '#ticket_reference_id' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end

    it 'generates correct ticket reference id with dm scope' do
      ticket = build_ticket(display_id: 1)
      metadata_overrides = {
        'ext_parent_channel_id' => 'C01E2PARENT',
        'ext_channel_id' => 'C01E2DIFFERENT'
      }
      obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket, metadata_overrides))

      # Get the actual ticket reference id
      reference_id = obj.send(:ticket_reference_id)[:reference_id]

      # Verify it contains the correct components
      expect(reference_id).to start_with('SERVICEBOT_NOTIFICATION_THREAD:')
      expect(reference_id).to include(":#{ticket.display_id}:")
      expect(reference_id).to end_with(':ticket:dm')
    end

    it 'generates correct ticket reference id with group scope' do
      ticket = build_ticket(display_id: 1)
      obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))

      # Get the actual ticket reference id
      reference_id = obj.send(:ticket_reference_id)[:reference_id]

      # Verify it contains the correct components
      expect(reference_id).to start_with('SERVICEBOT_NOTIFICATION_THREAD:')
      expect(reference_id).to include(":#{ticket.display_id}:")
      expect(reference_id).to end_with(':ticket:group')
    end
  end

  describe '#confirmation_payload_group' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    end

    it 'creates correct confirmation payload for group' do
      ticket = build_ticket(display_id: 1, subject: 'Test subject')
      allow_any_instance_of(Account).to receive(:multiturn_support_in_slack_channel?).and_return(true)
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::GroupScope::Submit.new(payload: payload(ticket))
      payload = obj.send(:confirmation_payload_group)
      expect(payload).to have_key(:is_markdown)
      expect(payload).to have_key(:body)
      expect(payload).to have_key(:realm)
      expect(payload).to have_key(:realm_thread_id)
      expect(payload).to have_key(:realm_workspace_id)
      expect(payload).to have_key(:group_id)
    end
  end
end
