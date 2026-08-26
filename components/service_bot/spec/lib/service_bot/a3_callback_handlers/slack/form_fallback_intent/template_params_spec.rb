# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::TemplateParams, type: :unit do
  let(:catalog_item) do
    double(
      'CatalogItem',
      id: 42,
      name: 'VPN Access',
      display_id: 'SR-42',
      catalog_item_url: 'https://acme.test/catalog/42'
    )
  end

  let(:account) do
    instance_double(
      Account,
      catalog_items: double(find_by: catalog_item),
      mee_agent_live_handover?: false,
      mee_slack_auto_ticket_creation?: false
    )
  end

  let(:params) do
    {
      product_ticket_id: 'ticket-root',
      intent_params: {
        messages: [
          {
            message_content: { content: 'plain message' },
            service_item_data: {
              catalog_id: 42,
              form_completion_type: 'COMPLEX',
              field_values: [{ id: 'f1', value: 'abc' }]
            }
          }
        ]
      },
      metadata: {
        channel_context: {
          scope: 'GROUP',
          conversation_id: 'conv-1',
          group_id: 'G9',
          channel_type: 'SLACK',
          message_id: 'msg-z'
        }
      }
    }.with_indifferent_access
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    fields = [{ name: 'priority', value: 'high' }]
    validator_double = instance_double(ServiceBot::ServiceRequestFieldValidator, valid_fields: fields)
    allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(validator_double)
  end

  describe '#call' do
    subject(:template_call) { described_class.new(params: params).call }

    it 'merges base template_params with VA/video flags (no context_switch_message; DM handler adds that)' do
      expect(template_call).not_to have_key(:context_switch_message)
      expect(template_call[:item_name]).to eq('VPN Access')
      expect(template_call[:display_id]).to eq('SR-42')
      expect(template_call[:field_value_map]).to eq('priority' => 'high')
      expect(template_call[:item_url]).to include('conversation_id=ticket-root')
      expect(template_call[:complex]).to be true
      expect(template_call[:scope]).to eq('GROUP')
      expect(template_call[:group_id]).to eq('G9')
      expect(template_call[:message_id]).to eq('msg-z')
    end

    it 'uses edit_draft button label when field_value_map is present' do
      intent = described_class.new(params: params)
      expect(intent.send(:button_label)).to eq(I18n.t('integrations.portal_template.edit_draft'))
    end

    it 'uses enter_details label when no valid fields' do
      intent = described_class.new(params: params)
      allow(ServiceBot::ServiceRequestFieldValidator).to receive(:new).and_return(
        instance_double(ServiceBot::ServiceRequestFieldValidator, valid_fields: [])
      )
      expect(intent.send(:button_label)).to eq(I18n.t('integrations.portal_template.enter_details'))
    end

    it 'builds ServiceRequestFieldValidator from freddy_params using service_item field_values' do
      vd = instance_double(ServiceBot::ServiceRequestFieldValidator, valid_fields: [])
      expect(ServiceBot::ServiceRequestFieldValidator).to receive(:new).with(
        params: satisfy do |p|
          fp = p.with_indifferent_access
          meta = fp[:responses].first[:intent_meta].with_indifferent_access
          meta[:service_item_id].to_i == 42 &&
            meta[:fields].map { |f| f.with_indifferent_access.symbolize_keys } == [{ id: 'f1', value: 'abc' }]
        end
      ).and_return(vd)

      described_class.new(params: params).send(:validator)
    end

    it 'resolves live help and video copy using agent_handover_channel_key from channel_type' do
      allow(account).to receive(:mee_agent_live_handover?).and_return(true)
      cfg = double(config: { slack: { live_help_url: 'https://meet.example/live', video_link_text: 'Join video' } })
      allow(Config).to receive(:agent_handover_links).and_return(cfg)
      intent = described_class.new(params: params)

      expect(intent.send(:agent_handover_channel_key)).to eq(:slack)
      expect(intent.send(:get_live_help_url)).to eq('https://meet.example/live')
      expect(intent.send(:get_video_link_text)).to eq('Join video')
    end

    it 'returns nil agent_handover_channel_key when channel_type is absent' do
      p = params.deep_dup
      p[:metadata][:channel_context].delete(:channel_type)
      intent = described_class.new(params: p.with_indifferent_access)

      expect(intent.send(:agent_handover_channel_key)).to be_nil
    end

    it 'maps mixed-case channel_type to symbol for config dig' do
      p = params.deep_dup
      p[:metadata][:channel_context][:channel_type] = 'SlAcK'
      intent = described_class.new(params: p.with_indifferent_access)

      expect(intent.send(:agent_handover_channel_key)).to eq(:slack)
    end

    describe '#agent_handover_channel_key' do
      it 'is nil when metadata has no channel_context' do
        p = params.deep_dup
        p[:metadata] = p[:metadata].except(:channel_context)
        intent = described_class.new(params: p.with_indifferent_access)

        expect(intent.send(:agent_handover_channel_key)).to be_nil
      end

      it 'is nil when channel_type is empty or only whitespace' do
        p_blank = params.deep_dup
        p_blank[:metadata][:channel_context][:channel_type] = ''
        expect(described_class.new(params: p_blank.with_indifferent_access).send(:agent_handover_channel_key)).to be_nil

        p_ws = params.deep_dup
        p_ws[:metadata][:channel_context][:channel_type] = "  \t  "
        expect(described_class.new(params: p_ws.with_indifferent_access).send(:agent_handover_channel_key)).to be_nil
      end

      it 'normalizes MS_TEAMS to :ms_teams and digs handover config' do
        p = params.deep_dup
        p[:metadata][:channel_context][:channel_type] = 'MS_TEAMS'
        allow(account).to receive(:mee_agent_live_handover?).and_return(true)
        cfg = double(config: { ms_teams: { live_help_url: 'https://teams.test/help', video_link_text: 'Join' } })
        allow(Config).to receive(:agent_handover_links).and_return(cfg)
        intent = described_class.new(params: p.with_indifferent_access)

        expect(intent.send(:agent_handover_channel_key)).to eq(:ms_teams)
        expect(intent.send(:get_live_help_url)).to eq('https://teams.test/help')
        expect(intent.send(:get_video_link_text)).to eq('Join')
      end
    end

    it 'uses empty handover_config when agent_handover_links is nil' do
      allow(account).to receive(:mee_agent_live_handover?).and_return(true)
      allow(Config).to receive(:agent_handover_links).and_return(nil)
      intent = described_class.new(params: params)

      expect(intent.send(:get_live_help_url)).to be_nil
      expect(intent.send(:get_video_link_text)).to be_nil
    end

    it 'returns nil video_link_text when slack config omits key' do
      allow(account).to receive(:mee_agent_live_handover?).and_return(true)
      cfg = double(config: { slack: { live_help_url: 'https://meet.example/live' } })
      allow(Config).to receive(:agent_handover_links).and_return(cfg)
      intent = described_class.new(params: params)

      expect(intent.send(:get_live_help_url)).to eq('https://meet.example/live')
      expect(intent.send(:get_video_link_text)).to be_nil
    end

    context 'when agent live handover is enabled' do
      before do
        allow(account).to receive(:mee_agent_live_handover?).and_return(true)
        cfg = double(config: { slack: { live_help_url: 'https://meet.example/live', video_link_text: 'Join video' } })
        allow(Config).to receive(:agent_handover_links).and_return(cfg)
      end

      it 'includes video_call_link and room_name from agent_handover_links config' do
        merged = described_class.new(params: params).call
        expect(merged[:video_call_link]).to eq('https://meet.example/live')
        expect(merged[:room_name]).to eq('Join video')
      end

      it 'returns nil links when handover config has no slack keys' do
        allow(Config).to receive(:agent_handover_links).and_return(double(config: {}))
        merged = described_class.new(params: params).call
        expect(merged[:video_call_link]).to be_nil
        expect(merged[:room_name]).to be_nil
      end
    end

    it 'marks VA auto incident creation when mixin predicates and auto_ticket allow it' do
      tpl = described_class.new(params: params)
      allow(tpl).to receive(:va_auto_incident_creation_enabled?).and_return(true)
      allow(tpl).to receive(:auto_ticket).and_return(double(present?: true))

      expect(tpl.call[:va_auto_incident_creation_enabled]).to be true
    end
  end
end
