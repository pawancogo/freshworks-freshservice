# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V2DmHandler, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt',
      intent_params: {
        messages: [
          {
            message_content: { content: 'hi' },
            service_item_data: { catalog_id: 1, form_completion_type: 'COMPLEX', field_values: [] }
          }
        ]
      },
      metadata: {
        channel_context: {
          scope: 'DM',
          conversation_id: 'conv-9',
          channel_type: 'ms_teams',
          fs_request_id: 'fs-1'
        }
      }
    }.with_indifferent_access
  end

  let(:account) do
    instance_double(
      Account,
      id: 1,
      mee_msteams_streaming?: false,
      msteams_v2_account?: true,
      mee_msteams_copilot_dm?: false,
      chat_ai_agent_studio_enabled?: false,
      conversational_support_in_msteams_channel?: false,
      slack_dm_thread_support?: false,
      va_summarize_enabled?: false
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1, name: 'Test User'))
    allow(ServiceBot::VaContextSwitchDataStore).to receive(:new).and_return(instance_double(ServiceBot::VaContextSwitchDataStore, call: true))
    allow(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams).to receive(:new)
      .and_return(instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams, call: { item_name: 'Svc' }))
  end

  describe '#call' do
    it 'runs VaContextSwitchDataStore, then posts non-streaming DM payload with scope switch ref' do
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('conv-9').and_return('ref-xyz')

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_dm_payload: { dm: 1 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { dm: 1 }).and_return(post)

      described_class.new(params: params).call
    end

    it 'uses teams_streaming_payload when streaming is on and a valid stream id exists' do
      allow(account).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
      allow(BaseRedis).to receive(:remove_key)

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_streaming_payload: { st: 1 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end

    it 'uses teams_dm_payload when streaming is on but no stream id' do
      allow(account).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return(nil)

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_dm_payload: { dm: 2 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end
  end

  describe 'context switch copy' do
    it 'merges ContextSwitchMessageBuilder output into template params for GROUP scope' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      allow(account).to receive(:mee_msteams_streaming?).and_return(false)
      allow(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).to receive(:new)
        .and_return(instance_double(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder, call: 'ctx-msg'))

      template_seen = false
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
        template_seen ||= args[:template_params][:context_switch_message] == 'ctx-msg'
        instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          teams_channel_payload: { ch: 1 },
          teams_dm_payload: { dm: 1 }
        )
      end
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: group_params).call
      expect(template_seen).to be true
    end
  end

  describe 'scope-switch helpers' do
    it 'posts check_dm payload when scope is GROUP' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      allow(account).to receive(:mee_msteams_streaming?).and_return(false)
      allow(account).to receive(:slack_dm_thread_support?).and_return(false)
      allow(account).to receive(:va_summarize_enabled?).and_return(false)
      allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(false)
      allow(account).to receive(:conversational_support_in_msteams_channel?).and_return(false)

      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).at_least(:once).and_return(post)

      described_class.new(params: group_params).call
    end

    it 'adds reference_id for group scope without account feature flags' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'
      allow(ServiceBot).to receive(:va_scope_switch_ref_id).with('conv-9').and_return('ref-123')

      out = described_class.new(params: group_params).send(:va_scope_switch_ref_id)
      expect(out[:reference_id]).to eq('ref-123')
    end

    it 'returns nil reference_id for DM scope' do
      dm_params = params.deep_dup
      dm_params[:metadata][:channel_context][:scope] = 'DM'

      out = described_class.new(params: dm_params).send(:va_scope_switch_ref_id)
      expect(out[:reference_id]).to be_nil
    end
  end
end

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V1DmHandler, type: :unit do
  let(:params) do
    {
      product_ticket_id: 'pt-trace',
      intent_params: {
        messages: [
          {
            message_content: { content: 'hi' },
            service_item_data: { catalog_id: 1, form_completion_type: 'PARTIAL', field_values: [] }
          }
        ]
      },
      metadata: {
        channel_context: {
          scope: 'DM',
          conversation_id: 'conv-9',
          channel_type: 'ms_teams',
          user_email: 'agent@example.com',
          fs_request_id: 'fs-1'
        }
      }
    }.with_indifferent_access
  end

  let(:account) do
    instance_double(
      Account,
      id: 1,
      conversational_support_in_msteams_channel?: false,
      chat_ai_agent_studio_enabled?: false
    )
  end

  let(:template_row) do
    {
      item_name: 'Cat',
      display_id: 42,
      field_value_map: { 'qty' => '1' },
      item_url: 'https://example.test/items/1?conversation_id=conv-9',
      complex: false,
      button_label: 'Enter details',
      display_message: 'Please finish the form.',
      scope: 'DM',
      group_id: nil,
      parent_thread_id: nil,
      ext_channel_id: nil,
      conversation_id: 'conv-9',
      ext_conversation_id: 'ext-c',
      ext_conversation_type: 'personal',
      va_auto_incident_creation_enabled: false,
      video_call_link: nil,
      room_name: nil
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1, name: 'Test User'))
    allow(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams).to receive(:new)
      .and_return(instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams, call: template_row))
  end

  describe '#call' do
    it 'posts the V1 collab payload built from :a3_msteams_sr_partial_form_fill' do
      built = { 'channelId' => 99, 'override' => { 'MS_TEAMS' => {} } }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:a3_msteams_sr_partial_form_fill)
        expect(kwargs[:to]).to eq('agent@example.com')
        v = kwargs[:values]
        expect(v).not_to have_key(:freddy_feedback)
        expect(v[:show_simple_submit]).to be true
        expect(v[:show_open_portal]).to be false
        expect(v[:submit_action_id]).to eq('FS_SERVICE_BOT_MSTEAMS_OPEN_REQUESTED_ITEMS_FORM_CONTINUE_IN_DM')
        expect(v[:trace_id]).to eq('pt-trace')
        expect(v[:field_value_map_json]).to include('qty')
        factory
      end

      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'passes nil :to when channel_context has no user_email (safe-nav on line 26)' do
      no_email = params.deep_dup
      no_email[:metadata][:channel_context] = no_email[:metadata][:channel_context].except(:user_email)

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :a3_msteams_sr_partial_form_fill
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: no_email).call
      expect(captured_to).to be_nil
    end

    it 'passes nil :to when channel_context is nil (line 26 safe-nav; values stubbed to skip TemplateParams)' do
      handler = described_class.new(params: params)
      allow(handler).to receive(:v1_template_values).and_return({ minimal: true })
      allow(handler).to receive(:channel_context).and_return(nil)
      allow(handler).to receive(:va_scope_switch_ref_id).and_return({ reference_id: nil })

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:values]).to eq({ minimal: true })
        captured_to = kwargs[:to]
        factory
      end

      handler.send(:form_fill_payload)

      expect(captured_to).to be_nil
    end

    it 'shows the open-portal button (and hides the simple-submit button) when the form is complex' do
      allow(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams).to receive(:new)
        .and_return(instance_double(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams, call: template_row.merge(complex: true, button_label: nil)))

      captured = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: { x: 1 })
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) { |k| captured = k[:values]; factory }
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured).not_to have_key(:freddy_feedback)
      expect(captured[:show_open_portal]).to be true
      expect(captured[:show_simple_submit]).to be false
    end

    it 'does NOT post a channel hint, persist VA scope-switch, or call ContextSwitchMessageBuilder (no context-switch on V1)' do
      group_params = params.deep_dup
      group_params[:metadata][:channel_context][:scope] = 'GROUP'

      pf = instance_double(ServiceBot::Message::PayloadFactory, call: { 'channelId' => 1 })
      allow(ServiceBot::Message::PayloadFactory).to receive(:new).and_return(pf)

      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)
      expect(ServiceBot::VaContextSwitchDataStore).not_to receive(:new)
      expect(ServiceBot::FreddyCallbackHandlers::Msteams::ContextSwitchMessageBuilder).not_to receive(:new)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).once.and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: group_params).call
    end
  end

  describe 'targeted line coverage' do
    # Passes user_email from metadata.channel_context as `to:` to PayloadFactory.
    it 'passes channel_context user_email as :to to PayloadFactory' do
      built = { 'channelId' => 7 }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(template: :a3_msteams_sr_partial_form_fill, to: 'agent@example.com')
      ).and_return(pf)
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call
    end

    # trace_id_for_submit fallback chain — second branch (fs_request_id).
    it 'falls back to metadata.fs_request_id when product_ticket_id is blank' do
      p = params.deep_dup
      p[:product_ticket_id] = ''
      p[:metadata][:channel_context][:fs_request_id] = 'fs-from-meta'

      captured = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: { x: 1 })
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) { |k| captured = k[:values]; factory }
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: p).call

      expect(captured[:trace_id]).to eq('fs-from-meta')
    end

    # trace_id_for_submit third branch — metadata.trace_id when product_ticket_id
    # and fs_request_id are both blank.
    it 'falls back to metadata.trace_id when product_ticket_id and fs_request_id are blank' do
      p = params.deep_dup
      p[:product_ticket_id] = ''
      p[:metadata][:channel_context].delete(:fs_request_id)
      p[:metadata][:channel_context][:trace_id] = 'trace-from-meta'

      captured = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: { x: 1 })
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) { |k| captured = k[:values]; factory }
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: p).call

      expect(captured[:trace_id]).to eq('trace-from-meta')
    end

    it 'trace_id_for_submit uses template conversation_id when metadata channel_context is nil' do
      handler = described_class.new(params: params.except(:product_ticket_id))
      allow(handler).to receive(:metadata_channel_context).and_return(nil)

      expect(handler.send(:trace_id_for_submit, template_row)).to eq('conv-9')
    end

    # Branch coverage for v1_dm_handler.rb:20 — `to: channel_context&.dig(:user_email)`
    # safe-nav else-branch when metadata.channel_context is nil. Falls back to
    # template_params[:conversation_id] in trace_id_for_submit too (also safe-nav else
    # for metadata_channel_context on lines 56-57).
    it 'passes nil :to and falls back through trace_id chain when metadata.channel_context is missing (covers safe-nav else-branches on lines 20, 56, 57)' do
      bare = {
        product_ticket_id: '',
        intent_params: {
          messages: [
            { message_content: { content: 'hi' }, service_item_data: { catalog_id: 1, form_completion_type: 'COMPLEX', field_values: [] } }
          ]
        }
      }.with_indifferent_access

      allow(ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams).to receive(:new)
        .and_return(instance_double(
          ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::TemplateParams,
          call: { display_message: 'd', complex: false, button_label: 'B', conversation_id: 'conv-fallback', scope: 'DM' }
        ))

      built = { 'channelId' => 'nil-cc' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      captured = nil
      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |k|
        captured = k
        pf
      end
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: bare).call

      expect(captured[:to]).to be_nil
      expect(captured[:params][:channel_context]).to eq({})
      expect(captured[:values][:trace_id]).to eq('conv-fallback')
    end
  end
end
