# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit, type: :controller do
  include TicketHelper

  def payload
    { "app_users": [{ "role": 2, "user_id": 3, "profile": { "is_oauth_done": 1, "bot": false, "profile_id": 3, "name": "Sivakumar Arumugam", "is_bot": false, "profile_unique_id": "sample@freshservice.com", "external_user_id": "U025UUP1G9J" } }], "client": { "channel_unique_id": "T01E2HECPHA", "account_id": 1, "account_domain": "suryabot-jun-3-prestaging.freshmrr.com", "account_cname": "", "org_id": 320442483083144950, "name": "fs-bifrost-test", "owner_application_id": 3, "channel_id": 1569, "application_id": 15 }, "action_block": { "payload_type": "view_submission", "payload": { "view": { "submit": { "emoji": true, "text": "Submit", "type": "plain_text" }, "blocks": [], "externalId": "", "privateMetadata": "{\"display_id\": 43,\"parent_thread_id\": \"1624864752.013000\",\"group_id\": 1416,\"trace_id\": \"ca3b43d2-cebd-48fe-adf8-ef2e67520ea3\",\"response_url\": \"https: \/\/hooks.slack.com\/actions\/T01E2HECPHA\/2230263440320\/x0SvuRBEr5CUcsYByJEwTPOA\"}", "type": "modal", "title": { "emoji": true, "text": "Place Request", "type": "plain_text" }, "clearOnClose": false, "previousViewId": nil, "appInstalledTeamId": "T01E2HECPHA", "rootViewId": "V0265BEK8MC", "submitDisabled": nil, "callbackId": "{\"action_id\": \"FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT\"}", "teamId": "T01E2HECPHA", "appId": "A0147QT6QJ0", "notifyOnClose": false, "id": "V0265BEK8MC", "state": {}, "botId": "B024KKAC20Y", "close": { "emoji": true, "text": "Cancel", "type": "plain_text" }, "hash": "1624864850.wtLRwtVe" }, "apiAppId": "A0147QT6QJ0", "enterprise": nil, "triggerId": "2228795634785.1478592431588.df27ed1d2b7f499e359f55eaa649f81d", "enterpriseInstall": false, "team": { "domain": "fs-bifrost-test", "id": "T01E2HECPHA", "enterpriseId": nil, "enterpriseName": nil }, "type": "view_submission", "responseUrls": nil, "user": { "teamId": "T01E2HECPHA", "name": "sivakumar.arumugam", "id": "U025UUP1G9J", "username": "sivakumar.arumugam" }, "cleared": false, "token": "dummy" }, "action_id": "FS_SERVICE_BOT_REQUESTED_ITEM_MODAL_SAVE_IN_DM_SUBMIT", "scope": "DM" }, "channel_type": "SLACK", "request_id": "0428f1f8-f619-4e65-962f-e5b6cc1fbeb3", "version": "channel", "id": "slack", "format": "json", "controller": "channel\/service_bot\/experience", "action": "create", "experience": { "app_users": [{ "role": 2, "user_id": 3, "profile": { "is_oauth_done": 1, "bot": false, "profile_id": 3, "name": "Sivakumar Arumugam", "is_bot": false, "profile_unique_id": "sample@freshservice.com", "external_user_id": "U025UUP1G9J" } }], "client": { "channel_unique_id": "T01E2HECPHA", "account_id": 1, "account_domain": "suryabot-jun-3-prestaging.freshmrr.com", "account_cname": "", "org_id": 320442483083144950, "name": "fs-bifrost-test", "owner_application_id": 3, "channel_id": 1569, "application_id": 15 }, "action_block": {}, "channel_type": "SLACK", "request_id": "0428f1f8-f619-4e65-962f-e5b6cc1fbeb3", "version": "channel", "id": "slack" }, "ticket_url": "https: \/\/localhost.freshservice-dev.com\/support\/tickets\/321?trace_id=ca3b43d2-cebd-48fe-adf8-ef2e67520ea3", "ticket_id": ticket.display_id, "user_email": @agent[:email] }
  end

  def ticket
    Account.current.tickets.last
  end

  it 'Calls hooks api and post message api' do
    @agent.make_current
    allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
    allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
    servicebot_thread = double('ServicebotThread', update!: true, meta: {})
    non_auto_ticket_relation = double('non_auto_ticket_relation')
    allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
    allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
    go_to_app_payload = { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Here is the ticket for your reference - <https://localhost.freshgenie.com/support/tickets/#{ticket.display_id}| [#{ticket.human_display_id}]> \n\n You can go to the servicebot app to see the details." } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Go to app" }, "url" => "slack://app?&id=A01C7D95XFY&tab=messages" }] }] } }, realm: "slack", realm_thread_id: "1624864752.013000", realm_workspace_id: 'T01E2HECPHA', reference_id: nil, group_id: 1416 }
    expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_payload).once
    ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
  end

  context "when chatgpt enabled" do
    it 'post the message in dm' do
      @agent.make_current
      allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).to receive(:chatgpt_enabled?).and_return(true)
      allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).and_return('success')
      servicebot_thread = double('ServicebotThread', update!: true, meta: {})
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      go_to_app_payload = { is_markdown: false, visible_to: User.current.email, body: { "SLACK" => { "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "Here is the ticket for your reference - <https://localhost.freshgenie.com/support/tickets/#{ticket.display_id}| [#{ticket.human_display_id}]> \n\n You can go to the servicebot app to see the details." } }, { "type" => "actions", "elements" => [{ "type" => "button", "text" => { "type" => "plain_text", "emoji" => true, "text" => "Go to app" }, "url" => "slack://app?&id=A01C7D95XFY&tab=messages" }] }] } }, realm: "slack", realm_thread_id: "1624864752.013000", realm_workspace_id: 'T01E2HECPHA', reference_id: nil, group_id: 1416 }
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::PostAsyncMessageWorker, params: go_to_app_payload).once
      ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
    end
  end

  context 'slack dm thread' do
    before do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      servicebot_thread = double('ServicebotThread', update!: true, meta: {})
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
    end
    context 'when slack_dm_thread_support? is true' do
      it 'sends thread reference id in payload' do
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
        @agent.make_current
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        obj.call
        expect(obj.send(:ticket_reference_id)[:reference_id]).to eq("SERVICEBOT_NOTIFICATION_THREAD:#{ticket.requester_id}:#{ticket.display_id}:ticket:dm")
      end

      it 'calls service bot notification thread class and saves the thread id' do
        @agent.make_current
        create_ticket({ status: 2, requester_id: @agent.id, display_id: 9865 })
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
        expect(ServiceBot::MessageDeliveredHandler::Notification).to receive(:new).with(params: { "channel_type": "SLACK", "item": { "ext_ch_msg_id": '1624864752.013000', "reference_id": "SERVICEBOT_NOTIFICATION_THREAD:#{User.current.id}:9865:ticket:dm" } }).and_return(double('Notification', call: nil))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when slack_dm_thread_support? is false' do
      it 'does not save thread id when dm thread support is disabled' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
        @agent.make_current
        expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end
  end

  context 'chatgpt_enabled? edge cases' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
      servicebot_thread = double('ServicebotThread', update!: true, meta: {})
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
    end

    context 'when FreddyConfigs.va_summary_enabled? is false' do
      it 'does not call chatgpt flow methods' do
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:post_ticket_confirmation_message)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:post_ticket_sync_message_in_dm_thread)
        expect(ServiceBot::Actions::ConfirmationMessage).to receive(:new).and_return(double('ConfirmationMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when Account.servicebot_chatgpt? is false' do
      it 'does not call chatgpt flow methods' do
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(false)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:post_ticket_confirmation_message)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:post_ticket_sync_message_in_dm_thread)
        expect(ServiceBot::Actions::ConfirmationMessage).to receive(:new).and_return(double('ConfirmationMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when both FreddyConfigs.va_summary_enabled? and Account.servicebot_chatgpt? are false' do
      it 'calls ConfirmationMessage instead of chatgpt flow' do
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(false)
        expect(ServiceBot::Actions::ConfirmationMessage).to receive(:new).and_return(double('ConfirmationMessage', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end
  end

  context 'save_dm_thread_id conditional' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
      servicebot_thread = double('ServicebotThread', update!: true, meta: {})
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
    end

    context 'when dm_thread_support_enabled? is false and chatgpt_enabled? is true' do
      it 'does not call MessageDeliveredHandler::Notification' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
        expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when dm_thread_support_enabled? is true and chatgpt_enabled? is false' do
      it 'does not call MessageDeliveredHandler::Notification' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(true)
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(true)
        expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when both dm_thread_support_enabled? and chatgpt_enabled? are false' do
      it 'does not call MessageDeliveredHandler::Notification' do
        allow_any_instance_of(Account).to receive(:slack_dm_thread_support?).and_return(false)
        allow(FreddyConfigs).to receive(:va_summary_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:servicebot_chatgpt?).and_return(false)
        expect(ServiceBot::MessageDeliveredHandler::Notification).not_to receive(:new)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end
  end

  context 'context switch flow' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
      servicebot_thread = double('ServicebotThread', update!: true, meta: {})
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
    end

    context 'when mee_slack_reactions_write? is true and scope_switch_data is present' do
      let(:scope_switch_data) do
        { group_id: 123, group_thread_id: '1234567890.123456', ext_channel_id: 'C01E2HECPHA' }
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
        allow_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).to receive(:workspace_id).and_return('T01E2HECPHA')
      end

      it 'calls handle_context_switch_flow' do
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).to receive(:handle_context_switch_flow).and_call_original
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end

      it 'saves channel thread info' do
        servicebot_thread = double('ServicebotThread', meta: {})
        # update! is called multiple times - once for save_slack_meta_info and once for save_channel_thread_info
        expect(servicebot_thread).to receive(:update!).with(hash_including(:meta)).at_least(:once)
        non_auto_ticket_relation = double('non_auto_ticket_relation')
        allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
        allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
        allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end

      it 'posts emoji in channel thread' do
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).with(
          params: hash_including(:slack_channel_id, :parent_thread_id, :workspace_id),
          emoji_name: 'admission_tickets'
        ).and_return(double('SlackEmojiHelper', call: 'success'))
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end

      it 'removes redis key after processing' do
        expect(BaseRedis).to receive(:remove_key)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end

      it 'does not pick the auto ticket' do
        ticket1 = create_ticket({ status: 2, requester_id: @agent.id })
        ticket2 = create_ticket({ status: 2, requester_id: @agent.id })
        auto_thread = ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket1,
          thread_id: '1624864752.013000',
          channel: :slack,
          scope: :dm_scope,
          meta: { auto_ticket: true }
        )
        non_auto_thread = ServicebotThread.create!(
          user_id: @agent.id,
          threadable: ticket2,
          thread_id: '1624864752.013000',
          channel: :slack,
          scope: :dm_scope
        )
        allow(ServicebotThread).to receive(:non_auto_ticket).and_call_original
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        result = obj.send(:servicebot_thread)
        expect(ServicebotThread).to have_received(:non_auto_ticket)
        expect(result.id).to eq(non_auto_thread.id)
        expect(result.id).not_to eq(auto_thread.id)
      end
    end

    context 'when mee_slack_reactions_write? is false' do
      it 'does not call handle_context_switch_flow' do
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return({ group_id: 123 }.to_json)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:handle_context_switch_flow)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when scope_switch_data is not present' do
      it 'does not call handle_context_switch_flow' do
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:handle_context_switch_flow)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end

    context 'when both mee_slack_reactions_write? is false and scope_switch_data is not present' do
      it 'does not call handle_context_switch_flow' do
        allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(false)
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        expect_any_instance_of(ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit).not_to receive(:handle_context_switch_flow)
        ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload).call
      end
    end
  end

  context 'scope_switch_data parsing' do
    before do
      @agent.make_current
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
      allow_any_instance_of(ServiceBot::Actions::SlackHooks).to receive(:call).and_return('success')
      allow_any_instance_of(Account).to receive(:mee_slack_reactions_write?).and_return(true)
      servicebot_thread = double('ServicebotThread', update!: true, meta: {})
      non_auto_ticket_relation = double('non_auto_ticket_relation')
      allow(ServicebotThread).to receive(:non_auto_ticket).and_return(non_auto_ticket_relation)
      allow(non_auto_ticket_relation).to receive(:find_by).and_return(servicebot_thread)
      allow(non_auto_ticket_relation).to receive(:find_by!).and_return(servicebot_thread)
    end

    context 'when raw_value is a valid JSON string' do
      it 'parses and returns the data' do
        scope_data = { group_id: 123, group_thread_id: '1234567890.123456' }
        allow(BaseRedis).to receive(:get_key).and_return(scope_data.to_json)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        expect(obj.send(:scope_switch_data)).to eq(scope_data.deep_symbolize_keys)
      end
    end

    context 'when raw_value is not a String' do
      it 'returns nil' do
        allow(BaseRedis).to receive(:get_key).and_return(12345)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end

    context 'when raw_value is an invalid JSON string' do
      it 'returns nil and logs error for JSON::ParserError' do
        allow(BaseRedis).to receive(:get_key).and_return('invalid json {')
        expect(Rails.logger).to receive(:error).with(/JSON parse error/)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end

    context 'when JSON parsing raises ArgumentError' do
      it 'returns nil and logs error' do
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        invalid_json = "\xAE\xBA"
        allow(JSON).to receive(:parse).with(invalid_json, symbolize_names: true).and_raise(ArgumentError.new('invalid byte sequence'))
        expect(Rails.logger).to receive(:error).with(/JSON parse error/)
        expect(obj.send(:parse_json_string, invalid_json)).to be_nil
      end
    end

    context 'when raw_value is nil' do
      it 'returns nil' do
        allow(BaseRedis).to receive(:get_key).and_return(nil)
        obj = ServiceBot::ExperienceHandler::Slack::ServiceRequest::DmScope::Submit.new(payload: payload)
        expect(obj.send(:scope_switch_data)).to be_nil
      end
    end
  end
end
