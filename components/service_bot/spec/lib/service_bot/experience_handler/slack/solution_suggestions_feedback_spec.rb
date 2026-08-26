# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback do
  before do
    @agent.make_current
  end

  def params
    {
      app_users: [
        {
          role: 1,
          user_id: 7839866231326643084,
          profile: {
            is_oauth_done: 1,
            timezone: 'Asia/Kolkata',
            bot: false,
            profile_id: 7839866231326643004,
            name: 'gnanasuriyan.gnanaoli',
            is_bot: false,
            profile_unique_id: 'sample@freshservice.com',
            external_user_id: 'U029VB1PUSF'
          }
        }
      ],
      client: {
        channel_unique_id: 'T029NCQJDAA',
        account_id: 1,
        account_domain: 'surya-servicebot-staging-aug-2.freshmrr.com',
        account_cname: '',
        org_id: 342181577263614195,
        name: 'surya-freshmrr-service-bot-staging',
        owner_application_id: 3,
        channel_id: 7839866231326566167,
        application_id: 15
      },
      action_block: {
        payload_type: 'block_actions',
        payload: {
          container: {
            ephemeral: true,
            attachmentId: nil,
            text: nil,
            type: 'message',
            messageTs: '1629103850.003400',
            app_unfurl: false,
            channelId: 'C029S4GA5M3'
          },
          apiAppId: 'A01JPL1QGSK',
          enterprise: nil,
          triggerId: '2383960012131.2328432625350.5dc9e59dc33bac1c91ef5665f9184bfb',
          channel: {
            name: 'va-for-slack-channels',
            id: 'C029S4GA5M3'
          },
          team: {
            domain: 'suryafreshmrr-gvh1315',
            id: 'T029NCQJDAA',
            enterpriseId: nil,
            enterpriseName: nil
          },
          type: 'block_actions',
          message: nil,
          token: 'dummy',
          responseUrl: 'https://hooks.slack.com/actions/T029NCQJDAA/2380736873861/pMdGXSLoROBkv01s4EowExCI',
          view: nil,
          enterpriseInstall: false,
          state: {
            values: {
            }
          },
          user: {
            teamId: 'T029NCQJDAA',
            name: 'gnanasuriyan.gnanaoli',
            id: 'U029VB1PUSF',
            username: 'gnanasuriyan.gnanaoli'
          },
          actions: [
            {
              initialOption: nil,
              initialConversations: nil,
              selectedChannel: nil,
              type: 'button',
              selectedDate: nil,
              selectedConversations: nil,
              initialChannel: nil,
              selectedConversation: nil,
              selectedOptions: nil,
              text: {
                emoji: true,
                text: ':thumbsup: Yes',
                type: 'plain_text'
              },
              placeholder: nil,
              value: '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES","channel_type":"SLACK","conversation_id":7839866231326582371,"group_id":7839866231326582371,"parent_thread_id":"1629103847.003100","trace_id":"282b2a8a-1134-4b35-ac7f-d36c23337de7","query_text":" printer issues"}',
              actionTs: '1629103871.673450',
              selectedTime: nil,
              minQueryLength: nil,
              selectedUsers: nil,
              initialConversation: nil,
              selectedChannels: nil,
              selectedUser: nil,
              initialUser: nil,
              selectedOption: nil,
              url: nil,
              initialDate: nil,
              initialUsers: nil,
              blockId: 'lEyKE',
              confirm: nil,
              initialTime: nil,
              initialChannels: nil,
              initialOptions: nil,
              actionId: 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES'
            }
          ]
        },
        action_id: 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES',
        scope: 'GROUP'
      },
      channel_type: 'SLACK',
      request_id: 'e19157d2-5ff3-4179-aa95-86c55d226196',
      version: 'channel',
      id: 'slack',
      format: 'json',
      controller: 'channel/service_bot/experience',
      action: 'create'
    }.with_indifferent_access
  end

  def slack_thumbs_down_params
    params.deep_dup.tap do |p|
      p[:action_block][:action_id] = 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO'
      p[:action_block][:payload][:actions][0][:actionId] = 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO'
      p[:action_block][:payload][:actions][0][:text][:text] = ':thumbsdown: No'
      p[:action_block][:payload][:actions][0][:value] =
        '{"action_id":"FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO","channel_type":"SLACK","conversation_id":7839866231326582371,"group_id":7839866231326582371,"parent_thread_id":"1629103847.003100","trace_id":"282b2a8a-1134-4b35-ac7f-d36c23337de7","query_text":" printer issues"}'
    end
  end

  def msteams_params
    # PayloadHelper#payload uses @params.dig(:action_block, :payload, :value, :data). Root
    # .with_indifferent_access does not wrap nested hashes, so :data must exist on +value+ as HWIA
    # (or a plain Hash with a symbol :data key) or +payload+ memoizes nil and +view_id+ raises.
    teams_submit_value = ActiveSupport::HashWithIndifferentAccess.new(
      action_id: 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES',
      is_helpful: true,
      conversation_id: '223334',
      trace_id: '123',
      channel_type: 'MS_TEAMS',
      scope: 'DM',
      data: {}
    )

    {
      event: 'INTERACTION',
      app_users: [
        {
          profile: {
            profile_unique_id: User.current.email,
            external_user_id: 'd220e5d4-f0fd-4ad6-92f7-628c59b4c57d'
          },
          user_id: '7839866231327305849'
        }
      ],
      client: {
        account_id: Account.current.id,
        channel_id: '7839866231326603920',
        organisation_id: '460350611790661229'
      },
      channel_type: 'MS_TEAMS',
      action_block: {
        payload_type: 'submit',
        scope: 'personal',
        action_id: 'message',
        payload: {
          value: teams_submit_value
        }
      },
      version: 'channel',
      id: 'msteams'
    }.with_indifferent_access
  end

  # ActiveSupport::HashWithIndifferentAccess#deep_dup can share nested references; PayloadHelper
  # needs +value[:data]+ present. Marshal gives an isolated tree for per-example mutation.
  def dup_msteams_params
    Marshal.load(Marshal.dump(msteams_params))
  end

  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators
  it 'returns enqueues the job to sidekiq and return {} response' do
    expect(ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback.new(params: params).call).to eq({})
  end

  it 'returns enqueues the job to sidekiq and return {} response' do
    expect(ServiceBot::ExperienceHandler::SolutionSuggestionsFeedback.new(params: msteams_params).call).to eq({})
  end

  it 'sets User.current' do
    User.reset_current
    ServiceBot::ExperienceHandler::SolutionSuggestionsFeedbackWorker.new.perform(params: params.merge(current_user_id: @agent.id))
    expect(User.current).to eq(@agent)
  end

  describe '#send_feedback_to_freddy' do
    it 'passes the correct trace_id to ServiceBot::Freddy::Feedback' do
      feedback_instance = instance_double('ServiceBot::Freddy::Feedback')
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(feedback_instance)
      allow(feedback_instance).to receive(:call)
      feedback_handler = described_class.new(params: msteams_params)
      feedback_handler.send(:send_feedback_to_freddy)
      expect(ServiceBot::Freddy::Feedback).to have_received(:new).with({ params: { conversation_id: '223334', event_source: 'freshchannels::ms_teams', is_helpful: true }, property: :solution_suggestions_feedback, trace_id: '123' })
    end

    it 'passes is_helpful false for Slack thumbs down' do
      feedback_instance = instance_double('ServiceBot::Freddy::Feedback')
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(feedback_instance)
      allow(feedback_instance).to receive(:call)
      described_class.new(params: slack_thumbs_down_params).send(:send_feedback_to_freddy)
      expect(ServiceBot::Freddy::Feedback).to have_received(:new).with(
        hash_including(
          trace_id: '282b2a8a-1134-4b35-ac7f-d36c23337de7',
          params: hash_including(is_helpful: false, conversation_id: 7_839_866_231_326_582_371)
        )
      )
    end
  end

  describe '#send_feedback_to_a3' do
    let(:feedback_api_double) { instance_double(ServiceBot::A3::FeedbackApi, call: nil) }

    def stub_agent_deployed(channel_type:, deployed:)
      allow(Account.current).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
      allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
        .with(Account.current.id, channel_type)
        .and_return(deployed)
    end

    it 'returns early without calling FeedbackApi when agent is not deployed on the channel' do
      stub_agent_deployed(channel_type: 'MS_TEAMS', deployed: false)
      expect(ServiceBot::A3::FeedbackApi).not_to receive(:new)

      feedback = described_class.new(params: msteams_params)
      # Logger interpolates #a3_feedback_payload before the guard; stub so MS Teams payload shape cannot raise.
      allow(feedback).to receive(:a3_feedback_payload).and_return({})
      feedback.send(:send_feedback_to_a3)
    end

    before do
      stub_agent_deployed(channel_type: 'SLACK', deployed: true)
      allow(ServiceBot::A3::FeedbackApi).to receive(:new).and_return(feedback_api_double)
      allow(BaseRedis).to receive(:key_exists?).and_return(false)
      allow(BaseRedis).to receive(:set_key_and_expiry)
      allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: true))
    end

    it 'calls FeedbackApi with built payload and marks Redis when feedback has not been sent' do
      described_class.new(params: params).call
      expect(feedback_api_double).to have_received(:call)
      expect(ServiceBot::A3::FeedbackApi).to have_received(:new).with(
        payload: hash_including(
          feedback_type: 'HELPFUL',
          product_ticket_id: 7_839_866_231_326_582_371
        )
      )
      expect(BaseRedis).to have_received(:set_key_and_expiry).with(
        match(/\AA3_FEEDBACK_SENT:#{Account.current.id}:7839866231326582371:#{@agent.id}:slack:282b2a8a-1134-4b35-ac7f-d36c23337de7\z/),
        1,
        1.day.to_i
      )
    end

    it 'skips FeedbackApi when duplicate feedback key exists' do
      allow(BaseRedis).to receive(:key_exists?).and_return(true)
      described_class.new(params: params).call
      expect(ServiceBot::A3::FeedbackApi).not_to have_received(:new)
    end

    it 'does not send feedback to Freddy when A3 handles it' do
      freddy = instance_double(ServiceBot::Freddy::Feedback, call: nil)
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(freddy)
      described_class.new(params: params).call
      expect(ServiceBot::Freddy::Feedback).not_to have_received(:new)
    end

    it 'routes FeedbackPayloadBuilder params through #a3_feedback_payload' do
      a3_payload = {
        product_ticket_id: 7_839_866_231_326_582_371,
        feedback_type: 'HELPFUL',
        channel_context: {},
        agent_response: nil
      }
      builder = instance_double(ServiceBot::A3::FeedbackPayloadBuilder, build: a3_payload)
      captured_builder_params = nil
      allow(ServiceBot::A3::FeedbackPayloadBuilder).to receive(:new) do |params:|
        captured_builder_params = params
        builder
      end

      described_class.new(params: params).call

      indiff = captured_builder_params.with_indifferent_access
      expect(indiff[:action_id]).to eq('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES')
      expect(indiff[:trace_id]).to be_present
      expect(indiff[:conversation_id]).to be_present
    end
  end

  describe '#add_emoji_to_thread' do
    let(:payload) { { channel_type: 'SLACK', action_block: { action_id: 'FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' } }.with_indifferent_access }

    context 'when channel_type is SLACK and feedback is helpful' do
      it 'calls SlackEmojiHelper with correct parameters' do
        allow(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to receive(:new).and_return(double(call: true))
        described_class.new(params: payload).send(:add_emoji_to_thread)
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).to have_received(:new).with(params: payload, emoji_name: 'thumbsup')
      end
    end
  end

  context 'when channel_type is MS_TEAMS' do
    it 'does not call SlackEmojiHelper' do
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).not_to receive(:new)
      described_class.new(params: msteams_params).send(:add_emoji_to_thread)
    end
  end
  context 'when feedback is not helpful' do
    it 'does not call SlackEmojiHelper for MS_TEAMS (channel guard runs first)' do
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).not_to receive(:new)
      described_class.new(params: msteams_params).send(:add_emoji_to_thread)
    end

    it 'does not call SlackEmojiHelper for Slack thumbs-down (!helpful? branch)' do
      expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).not_to receive(:new)
      described_class.new(params: slack_thumbs_down_params).send(:add_emoji_to_thread)
    end
  end

  describe 'private helpers' do
    subject(:handler) { described_class.new(params: params) }

    it '#conversation_id reads from Slack button value' do
      expect(handler.send(:conversation_id)).to eq(7_839_866_231_326_582_371)
    end

    it '#freddy_trace_id reads trace from Slack button value' do
      expect(handler.send(:freddy_trace_id)).to eq('282b2a8a-1134-4b35-ac7f-d36c23337de7')
    end

    context 'when MS_TEAMS (button_action_value is empty; conversation_id and trace_id from payload_value)' do
      subject(:msteams_handler) { described_class.new(params: msteams_params) }

      it '#conversation_id falls back to payload_value#dig(conversation_id)' do
        expect(msteams_handler.send(:conversation_id)).to eq('223334')
      end

      it '#freddy_trace_id falls back to payload_value#dig(trace_id)' do
        expect(msteams_handler.send(:freddy_trace_id)).to eq('123')
      end

      it '#freddy_trace_id is nil when Slack button trace and payload trace are both blank' do
        p = dup_msteams_params
        p[:action_block][:payload][:value][:trace_id] = ''
        expect(described_class.new(params: p).send(:freddy_trace_id)).to be_nil
      end

      it '#normalized_params_for_a3_feedback merges reply_to_id from payload replyToId into payload_value' do
        p = dup_msteams_params
        p[:action_block][:payload][:replyToId] = 'adaptive-card-99'
        norm = described_class.new(params: p).send(:normalized_params_for_a3_feedback)

        expect(norm[:reply_to_id]).to eq('adaptive-card-99')
        expect(norm[:conversation_id]).to eq('223334')
        expect(norm[:trace_id]).to eq('123')
      end

      it '#normalized_params_for_a3_feedback merges reply_to_id from value.data when payload replyToId is absent' do
        p = dup_msteams_params
        p[:action_block][:payload][:value][:data] = { replyToId: 'nested-reply-to-1' }
        norm = described_class.new(params: p).send(:normalized_params_for_a3_feedback)

        expect(norm[:reply_to_id]).to eq('nested-reply-to-1')
      end

      it '#normalized_params_for_a3_feedback omits reply_to_id when view_id is blank (compact)' do
        # Do not use +subject(:msteams_handler)+ here: other examples mutate dup'd trees; use an isolated copy.
        norm = described_class.new(params: dup_msteams_params).send(:normalized_params_for_a3_feedback)

        expect(norm[:reply_to_id]).to be_nil
        expect(norm['reply_to_id']).to be_nil
      end
    end

    context 'when Slack payload also has :value (prefers slack_button_action_value over teams_payload_value)' do
      let(:slack_params_with_payload_value) do
        params.deep_dup.tap do |p|
          p[:action_block][:payload][:value] = {
            conversation_id: 'from_payload_only',
            trace_id: 'trace-from-payload-only'
          }
        end
      end

      subject(:slack_handler) { described_class.new(params: slack_params_with_payload_value) }

      it '#conversation_id uses JSON from the button, not teams_payload_value' do
        expect(slack_handler.send(:conversation_id)).to eq(7_839_866_231_326_582_371)
      end

      it '#freddy_trace_id uses JSON from the button, not teams_payload_value' do
        expect(slack_handler.send(:freddy_trace_id)).to eq('282b2a8a-1134-4b35-ac7f-d36c23337de7')
      end
    end

    context 'when Slack button omits ids so teams_payload_value supplies conversation_id and trace_id' do
      let(:slack_params_teams_payload_fallback) do
        params.deep_dup.tap do |p|
          action = p[:action_block][:payload][:actions][0]
          value_hash = JSON.parse(action[:value])
          value_hash.delete('conversation_id')
          value_hash['trace_id'] = ''
          action[:value] = value_hash.to_json
          p[:action_block][:payload][:value] = {
            'conversation_id' => 'payload-conv-only',
            'trace_id' => 'payload-trace-only'
          }
        end
      end

      subject(:slack_fallback_handler) { described_class.new(params: slack_params_teams_payload_fallback) }

      it '#conversation_id falls back to teams_payload_value#dig(conversation_id)' do
        expect(slack_fallback_handler.send(:conversation_id)).to eq('payload-conv-only')
      end

      it '#freddy_trace_id falls back to teams_payload_value#dig(trace_id) when button trace is blank' do
        expect(slack_fallback_handler.send(:freddy_trace_id)).to eq('payload-trace-only')
      end
    end

    context 'when Slack button omits ids and payload has no :value (teams_payload_value is nil)' do
      let(:slack_params_no_teams_payload) do
        params.deep_dup.tap do |p|
          action = p[:action_block][:payload][:actions][0]
          value_hash = JSON.parse(action[:value])
          value_hash.delete('conversation_id')
          value_hash.delete('trace_id')
          action[:value] = value_hash.to_json
          pl = p[:action_block][:payload]
          pl.delete(:value)
          pl.delete('value')
        end
      end

      subject(:handler_without_payload_value) { described_class.new(params: slack_params_no_teams_payload) }

      it '#conversation_id is nil (slack_button falsy; safe-navigation skips dig)' do
        expect(handler_without_payload_value.send(:teams_payload_value)).to be_nil
        expect(handler_without_payload_value.send(:conversation_id)).to be_nil
      end

      it '#freddy_trace_id is nil when teams_payload_value is nil' do
        expect(handler_without_payload_value.send(:freddy_trace_id)).to be_nil
      end
    end

    context 'when teams_payload_value has blank trace_id string (presence filters dig result)' do
      let(:slack_params_blank_trace_in_teams_payload) do
        params.deep_dup.tap do |p|
          action = p[:action_block][:payload][:actions][0]
          value_hash = JSON.parse(action[:value])
          value_hash.delete('trace_id')
          action[:value] = value_hash.to_json
          p[:action_block][:payload][:value] = {
            'conversation_id' => 'from-payload',
            'trace_id' => ''
          }
        end
      end

      it '#freddy_trace_id is nil when dig returns blank trace' do
        h = described_class.new(params: slack_params_blank_trace_in_teams_payload)
        expect(h.send(:conversation_id)).to eq(7_839_866_231_326_582_371)
        expect(h.send(:freddy_trace_id)).to be_nil
      end
    end

    it '#normalized_params_for_a3_feedback returns slack button value including action_id and channel_type' do
      normalized = handler.send(:normalized_params_for_a3_feedback)
      expect(normalized[:action_id]).to eq('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES')
      expect(normalized[:channel_type]).to eq('SLACK')
    end

    it '#normalized_params_for_a3_feedback maps ms_teams to payload value including channel_type and scope from submit data' do
      h = described_class.new(params: msteams_params)
      normalized = h.send(:normalized_params_for_a3_feedback)
      expect(normalized[:conversation_id]).to eq('223334')
      expect(normalized[:channel_type]).to eq('MS_TEAMS')
      expect(normalized[:scope]).to eq('DM')
    end

    it '#normalized_params_for_a3_feedback preserves scope GROUP from submit data' do
      # Avoid Hash#deep_merge here: merging a plain Hash into payload[:value] can replace the nested
      # HashWithIndifferentAccess from +msteams_params+ and drop :data, so PayloadHelper#payload becomes nil.
      p = dup_msteams_params
      v = p.dig(:action_block, :payload, :value)
      v[:scope] = 'GROUP'
      v[:channel_type] = 'MS_TEAMS'
      v[:data] ||= {}

      normalized = described_class.new(params: p).send(:normalized_params_for_a3_feedback)
      expect(normalized[:scope]).to eq('GROUP')
    end

    it '#normalized_params_for_a3_feedback returns empty indifferent hash for unknown channel' do
      h = described_class.new(params: params.merge(channel_type: 'UNKNOWN'))
      expect(h.send(:normalized_params_for_a3_feedback)).to eq({}.with_indifferent_access)
    end

    it '#a3_feedback_key is memoized' do
      k1 = handler.send(:a3_feedback_key)
      k2 = handler.send(:a3_feedback_key)
      expect(k1).to eq(k2)
      expect(k1).to start_with('A3_FEEDBACK_SENT:')
    end
    it '#a3_feedback_key uses "none" for uuid when MS Teams top-level trace_id is absent' do
      agent_studio_teams = msteams_params.deep_merge(
        action_block: {
          payload: {
            value: {
              action_id: 'FS_SERVICE_BOT_MSTEAMS_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES',
              is_helpful: true,
              conversation_id: '940006082_x',
              channel_unique_id: 'cu-1',
              data: {
                uuid: '20585875-98d5-9780-b066-7265c3514dd9',
                response_id: '72977f92-a13d-44b9-9159-91803da8cd91',
                user_query: 'vpn',
                ref_ids: ['18617-null']
              }
            }
          }
        }
      )
      agent_studio_teams[:action_block][:payload][:value].delete(:trace_id)

      key = described_class.new(params: agent_studio_teams).send(:a3_feedback_key)
      expect(key).to end_with(':ms_teams:none')
    end
  end

  describe 'GCHAT branches' do
    let(:gchat_params_yes_dm) do
      {
        channel_type: 'GCHAT',
        app_users: [{ profile: { profile_unique_id: 'requester@example.com' } }],
        client: { channel_unique_id: 'spaces/AAA' },
        action_block: {
          action_id: 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES'
        }
      }.with_indifferent_access
    end

    let(:gchat_params_yes_group) do
      {
        channel_type: 'GCHAT',
        app_users: [{ profile: { profile_unique_id: 'requester@example.com' } }],
        client: { channel_unique_id: 'spaces/AAA' },
        action_block: {
          action_id: 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES'
        }
      }.with_indifferent_access
    end

    let(:gchat_params_no) do
      {
        channel_type: 'GCHAT',
        app_users: [{ profile: { profile_unique_id: 'requester@example.com' } }],
        client: { channel_unique_id: 'spaces/AAA' },
        action_block: {
          action_id: 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO'
        }
      }.with_indifferent_access
    end

    let(:preserved_context) { { 'parent_thread_id' => 'thr-1', 'group_id' => 'grp-1', 'trace_id' => 't', 'conversation_id' => 'c' } }
    let(:post_message_double) { instance_double(ServiceBot::Actions::PostMessage, call: 'success') }

    before do
      allow(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:parse).and_return(preserved_context)
      allow(ServiceBot::ExperienceHandler::Gchat::CardClickPayload).to receive(:raw_json_string)
        .and_return('{"trace_id":"trace-g","conversation_id":"conv-g"}')
      allow(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: nil))
      allow(SidekiqWorker).to receive(:enqueue)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
    end

    describe '#action_id (private)' do
      it 'resolves via SLACK lambda when channel_type is SLACK' do
        # Sanity: existing Slack path still uses dig(:action_block, :action_id).
        expect(described_class.new(params: params).send(:action_id))
          .to eq('FS_SERVICE_BOT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES')
      end

      it 'resolves via GCHAT lambda when channel_type is GCHAT' do
        expect(described_class.new(params: gchat_params_yes_dm).send(:action_id))
          .to eq('FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES')
      end
    end

    describe '#helpful? (private)' do
      it 'is true for GCHAT IN_DM_YES' do
        expect(described_class.new(params: gchat_params_yes_dm).send(:helpful?)).to be true
      end

      it 'is true for GCHAT IN_GROUP_YES' do
        expect(described_class.new(params: gchat_params_yes_group).send(:helpful?)).to be true
      end

      it 'is false for GCHAT IN_DM_NO' do
        expect(described_class.new(params: gchat_params_no).send(:helpful?)).to be false
      end
    end

    describe '#gchat_dm_feedback_action? (private)' do
      it 'returns true for *_IN_DM_* action_ids' do
        expect(described_class.new(params: gchat_params_yes_dm).send(:gchat_dm_feedback_action?)).to be true
      end

      it 'returns false for *_IN_GROUP_* action_ids' do
        expect(described_class.new(params: gchat_params_yes_group).send(:gchat_dm_feedback_action?)).to be false
      end
    end

    # +gchat_thank_you_response_or_empty+ now lives in
    # +ServiceBot::ExperienceHandler::Gchat::SolutionSuggestionsFeedback::ThankYouMessage+
    # and is mixed into the host class. The behaviour pinned here is the
    # public contract the host's +#call+ relies on.
    describe '#gchat_thank_you_response_or_empty (private)' do
      it 'POSTs the thank-you card via PostMessage and returns the wrapped empty view for helpful DM clicks' do
        handler = described_class.new(params: gchat_params_yes_dm)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)
        expect(post_message_double).to receive(:call)
        expect(handler.send(:gchat_thank_you_response_or_empty)).to eq(view: {})
      end

      it 'returns {} without posting when channel_type is not GCHAT' do
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        expect(described_class.new(params: params).send(:gchat_thank_you_response_or_empty)).to eq({})
      end

      it 'returns the wrapped empty view without posting on GCHAT thumbs-down (NotHelpfulFollowUp posts a different card)' do
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
        expect(described_class.new(params: gchat_params_no).send(:gchat_thank_you_response_or_empty)).to eq(view: {})
      end
    end

    describe '#gchat_thank_you_context (private)' do
      it 'mirrors channel_thread_id into dm_thread_id for *_IN_DM_* so the thank-you threads under the DM' do
        dm_context = described_class.new(params: gchat_params_yes_dm).send(:gchat_thank_you_context)
        expect(dm_context[:dm_thread_id]).to eq(dm_context[:channel_thread_id])
      end

      it 'leaves the context untouched for *_IN_GROUP_* (no DM thread re-routing)' do
        group_context = described_class.new(params: gchat_params_yes_group).send(:gchat_thank_you_context)
        expect(group_context).not_to have_key(:dm_thread_id)
      end
    end

    describe '#thank_you_payload (private)' do
      it 'uses dm_payload for *_IN_DM_* action ids' do
        factory = instance_double(ServiceBot::Actions::MessagePayloadFactory)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        expect(factory).to receive(:dm_payload).and_return(:dm)
        expect(factory).not_to receive(:channel_payload)
        expect(described_class.new(params: gchat_params_yes_dm).send(:thank_you_payload)).to eq(:dm)
      end

      it 'uses channel_payload for *_IN_GROUP_* action ids' do
        factory = instance_double(ServiceBot::Actions::MessagePayloadFactory)
        expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        expect(factory).to receive(:channel_payload).and_return(:ch)
        expect(factory).not_to receive(:dm_payload)
        expect(described_class.new(params: gchat_params_yes_group).send(:thank_you_payload)).to eq(:ch)
      end
    end

    describe '#add_emoji_to_thread for GCHAT' do
      it 'does not call SlackEmojiHelper for GCHAT (even on helpful feedback)' do
        expect(ServiceBot::ExperienceHandler::Slack::SlackEmojiHelper).not_to receive(:new)
        described_class.new(params: gchat_params_yes_dm).send(:add_emoji_to_thread)
      end
    end

    describe '#call end-to-end' do
      it 'enqueues the worker, sends feedback to Freddy, and returns the wrapped sync thank-you envelope' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          ServiceBot::ExperienceHandler::SolutionSuggestionsFeedbackWorker,
          hash_including(:params)
        )
        expect(ServiceBot::Freddy::Feedback).to receive(:new).and_return(double(call: nil))
        expect(described_class.new(params: gchat_params_yes_dm).call).to eq(view: {})
      end
    end
  end
end
