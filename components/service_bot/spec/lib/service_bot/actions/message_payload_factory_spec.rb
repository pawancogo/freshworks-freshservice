# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::Actions::MessagePayloadFactory do
  include TicketHelper

  before_all do
    @channel_payload_keys = [:is_markdown, :body, :realm, :realm_thread_id, :realm_workspace_id, :group_id, :reference_id]
    @channel_ephemeral_payload_keys = [:is_markdown, :visible_to, :body, :realm, :realm_thread_id, :realm_workspace_id, :group_id, :reference_id]
    @dm_payload_keys = [:is_markdown, :body, :realm, :realm_thread_id, :realm_workspace_id, :user_email, :reference_id]
    @collaboration_payload_keys_ms_teams = [:thread_parent_message, :thread, :conversation]
    @collaboration_payload_keys_slack = [:conversation, :message, :thread, :thread_parent_message]
    @ticket = create_ticket({subject: 'Test ticket for collab', status: Ticket::TicketField::TicketStatus::OPEN})
    @attachment_payload_keys = [:is_markdown, :realm, :user_email, :attachment]
    @teams_streaming_payload_keys = [:is_markdown, :reference_id, :body, :realm, :user_email, :act_as]
  end

  def test_thread_context
    {
      channel_type: 'ms_teams',
      thread_id: 1234
    }
  end

  def channel_context
    {
      channel_thread_id: '1234',
      channel_message_id: '9876',
      group_id: '1234',
      channel_type: 'slack'
    }
  end

  def channel_context_with_act_as
    {
      channel_message_id: '9876',
      group_id: '1234',
      channel_type: 'slack',
      act_as: :user
    }
  end
  def channel_context_with_message_thread_id
    {
      channel_message_id: '9876',
      group_id: '1234',
      channel_type: 'slack',
      realm_workspace_id: 'ABCD1234'
    }
  end
  def dm_context
    {
      user_email: 'sample@freshservice.com',
      channel_type: 'slack'
    }
  end

  def teams_streaming_context
    {
      channel_type: 'ms_teams',
      user_email: 'test.user@freshworks.com',
      fs_request_id: 'req_12345',
      stream_id: 'stream_67890'
    }
  end

  def template_params
    { user_name: 'Test User' }
  end

  def dm_context_collaboration_ms_teams
    { channel_type: 'ms_teams', ext_info: {
      realm: 'ms_teams',
      realm_channel_name: 'Head Office',
      realm_channel_id: '19:6c776589e5e8407eacf2e6d049d79b63@thread.tacv2',
      group_id: '7839866231326675754',
      realm_team_name: 'General',
      realm_team_id: 'deb05dfd-56e4-4e08-8a4e-3ed89d156e7e',
      group_parent_id: '2543' }
    }
  end

  def dm_context_collaboration_slack
    { channel_type: 'slack', ext_info: {
      realm: 'slack',
      realm_channel_name: 'slack-integration',
      group_id: '7839866231326695878'
      }
    }
  end

  def attachment_params
    {
      "type": "FILE", "media_url": Faker::Internet.url
    }
  end

  def template_params_collaboration_ms_teams
    { initiator: 'Test User', ticket: @ticket }
  end

  def template_params_collaboration_slack_incident
    template_params_collaboration_ms_teams.merge({ view_all_fields_size: 10, attachments_size: 5, due_by: 'Wed, 10 May at 16:25 PM'})
  end

  def template_params_collaboration_slack_service_request
    service_request_hash = {attachments: [{name: "Screenshot 2023-03-17 at 11.35.47 AM.png", link: "https://localfsdev.attachments.freshgenie.com/data/helpdesk/attachments/development/7/original/Screenshot%202023-03-17%20at%2011.35.47%20AM.png?Expires=1689681637&Signature=KcvXCOQODkrsKNiqO1~9YzZSRXzgUMWB8~qLzCIOymscPM2jFo-WpTloslB1XpO6bmX~n~8kTLcu50mDn~5~6WCMqfgSGAYhkr51T9acZeDUEjwW1ZPKXh5EXaTDffIT5tMd0UX~CfRsBRzSb9DAo~p9QTvLQsRE2AGzRoQ8IyYOlQWnEt8XkZHvcjVRjS7knS79QRAaw0KnEFFvqYLiUyuo0GvsO5kD3wHUMylYOH-6XSxh4HCutx635V50miAsnTy-O2WCpEX493VGH2OWij3MwMAwuX64fEOTysIHXNlVFqIHoUh6QKsHxLJ15XcBlTZE45~GPy5cjL-1O6ozGg__&Key-Pair-Id=APKAJKWROEMITMYHPSPQ"}], public_url: "https://localfsdev.freshservice-dev.com/public/tickets/57978540686f5b880a062fd938dd1e21191870c0a83331aea007b1b9339fd00e", id: 20, subject: "Request for Test User : Software", description: "", ticket_type: "Service Request", human_display_id: "SR-20", status: {id: 2, name: "Open"}, due_by: "Fri, 07 Jul 2023 14:00:00 IST +05:30", group: nil, priority: {id: 2, name: "Medium"}, requested_items_count: 1, requester: {email: "test.user@freshworks.com", id: 11, name: "Test User"}, responder: {}, url: "https://localfsdev.freshservice-dev.com/support/tickets/20", icon_url: "http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/services-default.png", requested_catalog_item: {custom_fields: [{name: "cf_test_number_3", column: "bigint_ri_01", label: "Test number", type: "number", level: nil, value: 100}], id: 15, created_at: "Tue, 04 Jul 2023 20:17:20 IST +05:30", updated_at: "Tue, 04 Jul 2023 20:17:20 IST +05:30", quantity: "__", stage: 1, loaned: false, cost_per_request: 0.0, remarks: nil, delivery_time: nil, is_parent: true, service_item_id: 1, service_item_name: "Software", price: "__"}}
    template_params_collaboration_slack_incident.merge({ service_request: service_request_hash, user_handle: '@test.user' })
  end

  describe '#channel_payload' do
    context 'when act_as is passed in channel_context' do
      it 'returns acts_as in the channel_payload' do
        template_params = { announcement: instance_double(Itil::Announcement, title: 'Test') }
        allow(SlackBlockKitBuilder).to receive(:render).with(
          params: template_params,
          template: :send_announcement
        ).and_return({})
        channel_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context_with_act_as,
          template: :send_announcement,
          template_params: template_params
        ).channel_payload
        expected_output = {
          is_markdown: false,
          body: { 'SLACK' => {} },
          realm: "slack",
          realm_thread_id: "9876",
          group_id: "1234",
          act_as: :user
        }
        expect(channel_payload).to include(expected_output)
      end
    end

    context 'when stream_id is passed and slack_group_streaming is enabled' do
      it 'includes stream_id in channel_payload' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        context_with_stream_id = channel_context.merge(stream_id: 'stream-123')
        channel_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: context_with_stream_id,
          template: :user_marked_helpful,
          template_params: template_params
        ).channel_payload
        expect(channel_payload[:stream_id]).to eq('stream-123')
      end
    end

    context 'when stream_id is passed on a gchat realm (no flag)' do
      # GChat streaming has no feature flag — if the integration is enabled, streaming is on.
      # The factory must therefore include stream_id in channel_payload unconditionally for gchat.
      it 'includes stream_id in channel_payload without checking slack_group_streaming' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
        context_with_stream_id = channel_context.merge(channel_type: 'gchat', stream_id: 'space-1.msg-1')
        channel_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: context_with_stream_id,
          template: :user_marked_helpful,
          template_params: template_params
        ).channel_payload
        expect(channel_payload[:stream_id]).to eq('space-1.msg-1')
      end
    end
    context 'when channel_message_id alone is passed' do
      it 'outputs channel_payload with channel_message_id in realm_thread_id' do
        channel_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context_with_message_thread_id,
          template: :user_marked_helpful,
          template_params: template_params
        ).channel_payload
        expect(channel_payload.keys).to match_array(@channel_payload_keys)
        expect(channel_payload[:realm_thread_id]).to eq(channel_context_with_message_thread_id[:channel_message_id])
      end
    end

    context 'when both channel_message_id and channel_thread_id is passed' do
      it 'outputs channel_payload with channel_thread_id in realm_thread_id' do
        channel_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context,
          template: :user_marked_helpful,
          template_params: template_params
        ).channel_payload
        expect(channel_payload.keys).to match_array(@channel_payload_keys)
        expect(channel_payload[:realm_thread_id]).to eq(channel_context[:channel_thread_id])
      end
    end
  end

  describe '#channel_ephemeral_payload' do
    it 'outputs channel_ephemeral_payload' do
      channel_ephemeral_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: channel_context,
        template: :user_marked_helpful,
        template_params: template_params
      ).channel_ephemeral_payload
      expect(channel_ephemeral_payload.keys).to match_array(@channel_ephemeral_payload_keys)
    end

    context 'when stream_id is passed and slack_group_streaming is enabled' do
      it 'includes stream_id in channel_ephemeral_payload' do
        @agent.make_current
        allow(Account.current).to receive(:slack_group_streaming?).and_return(true)
        context_with_stream_id = channel_context.merge(stream_id: 'stream-456', user_email: @agent.email)
        ephemeral_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: context_with_stream_id,
          template: :user_marked_helpful,
          template_params: template_params
        ).channel_ephemeral_payload
        expect(ephemeral_payload[:stream_id]).to eq('stream-456')
      end
    end
  end

  describe '#dm_payload' do
    it 'outputs dm_payload' do
      dm_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :user_marked_helpful,
        template_params: template_params
      ).dm_payload
      expect(dm_payload.keys).to match_array(@dm_payload_keys)
    end

    context 'when stream_id is passed on a gchat realm (no flag)' do
      # GChat dm streaming is always-on: no +mee_slack_streaming?+ equivalent flag is consulted.
      it 'includes stream_id in dm_payload without any slack flag being enabled' do
        @agent.make_current
        allow(Account.current).to receive(:mee_slack_streaming?).and_return(false)
        ctx = dm_context.merge(channel_type: 'gchat', stream_id: 'space-1.msg-7')
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: ctx,
          template: :user_marked_helpful,
          template_params: template_params
        ).dm_payload
        expect(payload[:stream_id]).to eq('space-1.msg-7')
      end
    end
  end

  describe '#collaboration_payload' do
    it 'outputs collaboration_payload for msteams' do
      thread_parent_message_keys = [:body, :ext_body, :post_as, :opt, :metadata, :source, :user_add, :type]
      thread_keys = [:context]
      conversation_keys = [:type, :ext_info]
      collaboration_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context_collaboration_ms_teams,
        template: :ticket_collaboration,
        template_params: template_params_collaboration_ms_teams
      ).collaboration_payload_ms_teams
      expect(collaboration_payload.keys).to match_array(@collaboration_payload_keys_ms_teams)
      expect(collaboration_payload[:thread_parent_message].keys).to match_array(thread_parent_message_keys)
      expect(collaboration_payload[:thread].keys).to match_array(thread_keys)
      expect(collaboration_payload[:conversation].keys).to match_array(conversation_keys)
    end
    context 'when slack is installed' do
      it 'outputs collaboration_payload for incident' do
        thread_parent_and_message_keys = [:body, :ext_body, :post_as, :opt, :metadata, :source, :user_add, :type]
        thread_keys = [:context]
        conversation_keys = [:type, :ext_info]
        collaboration_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: dm_context_collaboration_slack,
          template: :incident_ticket_collaboration,
          template_params: template_params_collaboration_slack_incident
        ).collaboration_payload_slack
        expect(collaboration_payload.keys).to match_array(@collaboration_payload_keys_slack)
        expect(collaboration_payload[:thread_parent_message].keys).to match_array(thread_parent_and_message_keys)
        expect(collaboration_payload[:thread].keys).to match_array(thread_keys)
        expect(collaboration_payload[:conversation].keys).to match_array(conversation_keys)
        expect(collaboration_payload[:message].keys).to match_array(thread_parent_and_message_keys)
      end

      it 'outputs collaboration_payload for service request' do
        thread_parent_and_message_keys = [:body, :ext_body, :post_as, :opt, :metadata, :source, :user_add, :type]
        thread_keys = [:context]
        conversation_keys = [:type, :ext_info]
        collaboration_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: dm_context_collaboration_slack,
          template: :sr_ticket_collaboration,
          template_params: template_params_collaboration_slack_service_request
        ).collaboration_payload_slack
        expect(collaboration_payload.keys).to match_array(@collaboration_payload_keys_slack)
        expect(collaboration_payload[:thread_parent_message].keys).to match_array(thread_parent_and_message_keys)
        expect(collaboration_payload[:thread].keys).to match_array(thread_keys)
        expect(collaboration_payload[:conversation].keys).to match_array(conversation_keys)
        expect(collaboration_payload[:message].keys).to match_array(thread_parent_and_message_keys)
      end
    end

    context 'when message is sent to an existing thread' do
      it 'outputs collaboration_thread_message_payload for ms teams' do
        allow(AssetHelper).to receive(:cdn_url).and_return('http://dummy_cdn.com/asset1.png')
        message_keys = [:body, :ext_body, :post_as, :opt, :metadata, :source, :user_add, :type]
        thread_keys = [:context, :id]
        thread_msg_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: test_thread_context,
          template: :ms_teams_conversation_summary,
          template_params: template_params_collaboration_ms_teams.merge({ conv_summary_text: 'test summary' })
        ).collaboration_thread_message_payload
        expect(thread_msg_payload.keys).to match_array(@collaboration_payload_keys_slack)
        expect(thread_msg_payload[:thread_parent_message]).to be_nil
        expect(thread_msg_payload[:thread].keys).to match_array(thread_keys)
        expect(thread_msg_payload[:conversation]).to be_nil
        expect(thread_msg_payload[:message].keys).to match_array(message_keys)
      end

      it 'outputs collaboration_thread_message_payload for slack' do
        allow(AssetHelper).to receive(:cdn_url).and_return('http://dummy_cdn.com/asset1.png')
        message_keys = [:body, :ext_body, :post_as, :opt, :metadata, :source, :user_add, :type]
        thread_keys = [:context, :id]
        thread_msg_payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: test_thread_context.merge({ channel_type: 'slack'}),
          template: :slack_conversation_summary,
          template_params: template_params_collaboration_ms_teams.merge({ conv_summary_text: 'test summary' })
        ).collaboration_thread_message_payload
        expect(thread_msg_payload.keys).to match_array(@collaboration_payload_keys_slack)
        expect(thread_msg_payload[:thread_parent_message]).to be_nil
        expect(thread_msg_payload[:thread].keys).to match_array(thread_keys)
        expect(thread_msg_payload[:conversation]).to be_nil
        expect(thread_msg_payload[:message].keys).to match_array(message_keys)
      end
    end
  end

  describe '#attachment_payload' do
    it 'outputs attachment_payload' do
      attachment_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :user_marked_helpful,
        attachment: attachment_params
      ).attachment_dm_payload
      expect(attachment_payload.keys).to match_array(@attachment_payload_keys)
    end
  end

  describe '#teams_dm_payload' do
    let(:copilot_dm_context) { { channel_type: 'ms_teams', user_email: 'test@example.com', ext_conversation_type: 'groupChat', ext_conversation_id: '19:abc@thread.v2' } }

    before do
      allow(SlackBlockKitBuilder).to receive(:render).and_return({})
    end

    context 'when copilot dm is enabled and group_chat_conversation' do
      before do
        allow(Account.current).to receive(:mee_msteams_copilot_dm?).and_return(true)
      end

      it 'returns realm_group_chat_id instead of user_email' do
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: copilot_dm_context,
          template: :text_message,
          template_params: { message: 'test' }
        ).teams_dm_payload
        expect(payload[:realm_group_chat_id]).to eq('19:abc@thread.v2')
      end
    end

    context 'when standard Teams DM (not Copilot group chat)' do
      let(:teams_dm_ctx) do
        { channel_type: 'ms_teams', user_email: 'u@example.com' }
      end

      before do
        allow(Account.current).to receive(:mee_msteams_copilot_dm?).and_return(false)
        allow(SlackBlockKitBuilder).to receive(:render).and_return({})
      end

      it 'sets user_email and omits reference_id when reference_id is blank' do
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: teams_dm_ctx,
          template: :text_message,
          template_params: { message: 'hi' }
        ).teams_dm_payload
        expect(payload[:user_email]).to eq('u@example.com')
        expect(payload).not_to have_key(:reference_id)
      end

      it 'includes reference_id when context has a present reference_id' do
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: teams_dm_ctx.merge(reference_id: 'va-ref-1'),
          template: :text_message,
          template_params: { message: 'hi' }
        ).teams_dm_payload
        expect(payload[:reference_id]).to eq('va-ref-1')
      end
    end
  end

  describe '#teams_channel_payload' do
    before do
      allow(SlackBlockKitBuilder).to receive(:render).and_return({})
    end

    let(:teams_ch_ctx) do
      {
        channel_type: 'ms_teams',
        group_id: 'g-1',
        channel_thread_id: 'thread-1'
      }
    end

    it 'builds Teams channel payload with realm_thread_id from channel_thread_id' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_ch_ctx,
        template: :text_message,
        template_params: { message: 'x' }
      ).teams_channel_payload
      expect(payload[:realm_thread_id]).to eq('thread-1')
      expect(payload[:group_id]).to eq('g-1')
      expect(payload[:act_as]).to eq('bot')
      expect(payload).not_to have_key(:reference_id)
    end

    it 'includes reference_id when context has a present reference_id' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_ch_ctx.merge(reference_id: 'r2'),
        template: :text_message,
        template_params: { message: 'x' }
      ).teams_channel_payload
      expect(payload[:reference_id]).to eq('r2')
    end
  end

  describe '#channel_payload parent_group_id' do
    it 'prefers parent_group_id over group_id for group_id field' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: {
          channel_type: 'slack',
          channel_message_id: 'm1',
          group_id: 'inner',
          parent_group_id: 'parent-g'
        },
        template: :user_marked_helpful,
        template_params: template_params
      ).channel_payload
      expect(payload[:group_id]).to eq('parent-g')
    end
  end

  describe '#task_fetch_payload' do
    it 'embeds rendered adaptive card and template sizing' do
      card = { 'type' => 'AdaptiveCard', 'version' => '1.4' }
      allow(SlackBlockKitBuilder).to receive(:render).and_return(card)
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :test_task,
        template_params: { title: 'Task title', height: 'small', width: 'full' }
      ).task_fetch_payload

      expect(payload[:type]).to eq('task')
      expect(payload.dig(:view, :task, :value, :title)).to eq('Task title')
      expect(payload.dig(:view, :task, :value, :height)).to eq('small')
      expect(payload.dig(:view, :task, :value, :width)).to eq('full')
      expect(payload.dig(:view, :task, :value, :card, :content)).to eq(card)
    end
  end

  describe '#iframe_payload' do
    it 'builds task view with url and string title' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :test_iframe,
        template_params: { title: :sym_title, link: 'https://example.com/frame' }
      ).iframe_payload

      expect(payload.dig(:view, :task, :value, :title)).to eq('sym_title')
      expect(payload.dig(:view, :task, :value, :url)).to eq('https://example.com/frame')
      expect(payload.dig(:view, :task, :value, :height)).to eq('large')
      expect(payload.dig(:view, :task, :value, :width)).to eq('medium')
    end
  end

  describe '#update_card_payload' do
    it 'wraps rendered content in AdaptiveCardUpdate' do
      rendered = { 'body' => [] }
      allow(SlackBlockKitBuilder).to receive(:render).and_return(rendered)
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :test_update,
        template_params: { view_id: 99 }
      ).update_card_payload

      expect(payload[:type]).to eq('AdaptiveCardUpdate')
      expect(payload[:viewId]).to eq('99')
      expect(payload.dig(:view, :cards)).to eq([rendered])
    end
  end

  describe '#card_response_payload' do
    it 'returns AdaptiveCard wrapper with single card' do
      rendered = { 'type' => 'AdaptiveCard' }
      allow(SlackBlockKitBuilder).to receive(:render).and_return(rendered)
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: dm_context,
        template: :test_card,
        template_params: {}
      ).card_response_payload

      expect(payload[:type]).to eq('AdaptiveCard')
      expect(payload.dig(:view, :cards)).to eq([rendered])
    end
  end

  describe '#dm_payload stream_id (Slack + flags)' do
    it 'includes stream_id when mee_slack_streaming? is enabled' do
      @agent.make_current
      allow(Account.current).to receive(:mee_slack_streaming?).and_return(true)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      ctx = dm_context.merge(stream_id: 'stream-slack-1')
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: ctx,
        template: :user_marked_helpful,
        template_params: template_params
      ).dm_payload
      expect(payload[:stream_id]).to eq('stream-slack-1')
    end
  end

  describe '#teams_streaming_payload' do
    let(:mock_block_kit_response) { { 'type' => 'message', 'text' => 'Test streaming message' } }

    before do
      allow(SlackBlockKitBuilder).to receive(:render).with(
        params: template_params,
        template: :streaming_response
      ).and_return(mock_block_kit_response)
    end

    context 'when copilot dm is enabled and group_chat_conversation' do
      let(:copilot_streaming_context) { teams_streaming_context.merge(ext_conversation_type: 'groupChat', ext_conversation_id: '19:xyz@thread.v2') }

      before do
        allow(Account.current).to receive(:mee_msteams_copilot_dm?).and_return(true)
      end

      it 'returns realm_group_chat_id' do
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: copilot_streaming_context,
          template: :streaming_response,
          template_params: template_params
        ).teams_streaming_payload
        expect(payload[:realm_group_chat_id]).to eq('19:xyz@thread.v2')
      end
    end

    it 'outputs teams_streaming_payload with correct structure' do
      teams_streaming_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_streaming_context,
        template: :streaming_response,
        template_params: template_params
      ).teams_streaming_payload
      expect(teams_streaming_payload.keys).to match_array(@teams_streaming_payload_keys)
    end

    it 'outputs teams_streaming_payload with correct values' do
      teams_streaming_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_streaming_context,
        template: :streaming_response,
        template_params: template_params
      ).teams_streaming_payload

      expected_output = {
        "is_markdown": true,
        "reference_id": 'req_12345',
        "realm": 'ms_teams',
        "user_email": 'test.user@freshworks.com',
        "act_as": 'bot'
      }
      expect(teams_streaming_payload).to include(expected_output)
    end

    it 'omits reference_id in teams_streaming_payload when fs_request_id and reference_id are blank' do
      teams_streaming_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_streaming_context.merge(fs_request_id: nil, reference_id: nil),
        template: :streaming_response,
        template_params: template_params
      ).teams_streaming_payload
      expect(teams_streaming_payload).not_to have_key(:reference_id)
    end

    it 'includes body_with_stream_info in the payload' do
      teams_streaming_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_streaming_context,
        template: :streaming_response,
        template_params: template_params
      ).teams_streaming_payload

      expect(teams_streaming_payload[:body]).to have_key('MS_TEAMS')
      expect(teams_streaming_payload[:body]['MS_TEAMS']).to include(mock_block_kit_response)
      expect(teams_streaming_payload[:body]['MS_TEAMS']).to include('entity_type' => 'STREAM_ENTITY')
      expect(teams_streaming_payload[:body]['MS_TEAMS']).to include('entities')
    end

    it 'includes stream_entity in the entities array' do
      teams_streaming_payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: teams_streaming_context,
        template: :streaming_response,
        template_params: template_params
      ).teams_streaming_payload

      entities = teams_streaming_payload[:body]['MS_TEAMS']['entities']
      expect(entities).to be_an(Array)
      expect(entities.first).to include(
        'type' => 'streaminfo',
        'streamType' => 'final',
        'streamSequence' => 6,
        'streamId' => 'stream_67890'
      )
    end
  end

  # GChat streaming is always-on (no realm flag), unlike slack/msteams. These
  # tests pin down the +stream_id+ inclusion rules per payload shape and the
  # act_as passthrough for channel_payload.
  describe 'streaming gates and optional fields' do
    let(:gchat_group_context) do
      {
        channel_type: 'gchat',
        channel_thread_id: 'spaces/AAAA/threads/T1',
        group_id: 'G1',
        realm_workspace_id: 'spaces/AAAA',
        stream_id: 'spaces/AAAA.messages/M1'
      }
    end

    let(:gchat_dm_context) do
      {
        channel_type: 'gchat',
        user_email: 'u@example.com',
        realm_workspace_id: 'spaces/AAAA',
        stream_id: 'spaces/AAAA.messages/M1'
      }
    end

    before do
      allow(SlackBlockKitBuilder).to receive(:render).and_return({ 'cardsV2' => [] })
    end

    it 'attaches stream_id to gchat channel_payload without any account flag' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: gchat_group_context,
        template: :test_template,
        template_params: {}
      ).channel_payload
      expect(payload[:stream_id]).to eq('spaces/AAAA.messages/M1')
    end

    it 'attaches stream_id to gchat dm_payload without any account flag' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: gchat_dm_context,
        template: :test_template,
        template_params: {}
      ).dm_payload
      expect(payload[:stream_id]).to eq('spaces/AAAA.messages/M1')
    end

    it 'attaches stream_id to gchat channel_ephemeral_payload without any account flag' do
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: gchat_group_context.merge(user_email: 'u@example.com'),
        template: :test_template,
        template_params: {}
      ).channel_ephemeral_payload
      expect(payload[:stream_id]).to eq('spaces/AAAA.messages/M1')
    end

    it 'gates slack channel_payload stream_id behind slack_group_streaming?' do
      allow(Account.current).to receive(:slack_group_streaming?).and_return(false)
      context = gchat_group_context.merge(channel_type: 'slack')
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: context,
        template: :test_template,
        template_params: {}
      ).channel_payload
      expect(payload).not_to have_key(:stream_id)
    end

    it 'propagates act_as when provided in the context' do
      context = gchat_group_context.merge(act_as: :user)
      payload = ServiceBot::Actions::MessagePayloadFactory.new(
        context: context,
        template: :test_template,
        template_params: {}
      ).channel_payload
      expect(payload[:act_as]).to eq(:user)
    end
  end

  describe '#gchat_experience_response' do
    it 'returns the raw block-kit render output' do
      rendered = { 'cardsV2' => [{ 'card' => {} }] }
      allow(SlackBlockKitBuilder).to receive(:render).with(
        params: {}, template: :test_template
      ).and_return(rendered)

      factory = ServiceBot::Actions::MessagePayloadFactory.new(
        context: { channel_type: 'gchat' },
        template: :test_template,
        template_params: {}
      )
      expect(factory.gchat_experience_response).to eq(rendered)
    end
  end
end
