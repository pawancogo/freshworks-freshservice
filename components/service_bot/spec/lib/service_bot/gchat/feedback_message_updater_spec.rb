# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::FeedbackMessageUpdater, type: :unit do
  let(:trace_id) { '3d707844-6606-4232-ad3c-947f30f8f3ed' }
  let(:full_resource_name) { 'spaces/AAQAulTJHH4/messages/fjjWK3hNZvo.ZW0F3hCJo6M' }
  let(:normalized_msg_id) { 'fjjWK3hNZvo.ZW0F3hCJo6M' }
  let(:channel_context) do
    {
      realm_workspace_id: 'C01855jxx',
      channel_thread_id: 'spaces/AAQAulTJHH4/threads/fjjWK3hNZvo',
      group_id: 7_839_866_231_326_864_202,
      user_email: 'exaigchatadmin@freshpo.com'
    }
  end
  let(:experience_params) do
    {
      action_block: {
        payload: {
          message: {
            'name' => full_resource_name,
            'cardsV2' => [
              {
                'card' => {
                  'sections' => [
                    { 'widgets' => [{ 'decoratedText' => { 'text' => 'Answer body', 'wrapText' => true } }] },
                    { 'widgets' => [{ 'buttonList' => { 'buttons' => [
                      { 'text' => '👍', 'onClick' => { 'action' => { 'function' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_YES' } } },
                      { 'text' => '👎', 'onClick' => { 'action' => { 'function' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_GROUP_NO' } } },
                      { 'text' => 'Create ticket ↗️', 'onClick' => { 'openLink' => { 'url' => 'https://example.com/support/tickets/new' } } }
                    ] } }] }
                  ]
                }
              }
            ]
          }
        }
      }
    }
  end

  before do
    allow(Current::PartnerMigration).to receive(:partner_migration_enabled?).and_return(false)
  end

  describe '.call' do
    it 'does not blow up on LOG_PREFIX and issues an UpdateMessage with the normalized stream_id' do
      update_instance = instance_double(ServiceBot::Actions::UpdateMessage, call: 'ok')
      expect(ServiceBot::Actions::UpdateMessage).to receive(:new) do |payload:|
        expect(payload[:stream_id]).to eq(normalized_msg_id)
        expect(payload[:realm]).to eq('gchat')
        expect(payload[:realm_workspace_id]).to eq('C01855jxx')
        expect(payload[:group_id]).to eq(7_839_866_231_326_864_202)
        body = payload.dig(:body, 'GCHAT')
        expect(body['cards']).not_to be_empty
        buttons = body['cards'].flat_map { |c| c.dig('card', 'sections') }
                               .flat_map { |s| Array(s['widgets']) }
                               .flat_map { |w| w.dig('buttonList', 'buttons') }
                               .compact
        expect(buttons.map { |b| b['text'] }).to eq(['Create ticket ↗️'])
        update_instance
      end

      described_class.call(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        experience_params: experience_params
      )
    end

    it 'strips the feedback row but preserves answer/article sections for HWIA input on DM thumbs-down' do
      hwia_params = experience_params.deep_dup.with_indifferent_access
      hwia_params[:action_block][:payload][:message]['cardsV2'] = [
        {
          'card' => {
            'sections' => [
              { 'widgets' => [{ 'decoratedText' => { 'text' => 'To resolve VPN issues...', 'wrapText' => true } }] },
              { 'widgets' => [
                { 'decoratedText' => { 'text' => 'View Sources', 'wrapText' => true } },
                { 'buttonList' => { 'buttons' => [
                  { 'text' => '📖 Steps to resolve VPN issues',
                    'type' => 'BORDERLESS',
                    'onClick' => { 'openLink' => { 'url' => 'https://example.com/support/solutions/articles/24184?trace_id=x' } } }
                ] } }
              ] },
              { 'widgets' => [{ 'buttonList' => { 'buttons' => [
                { 'text' => '👍', 'onClick' => { 'action' => { 'function' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_YES' } } },
                { 'text' => '👎', 'onClick' => { 'action' => { 'function' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_DM_NO' } } },
                { 'text' => 'Create ticket ↗️', 'onClick' => { 'openLink' => { 'url' => 'https://example.com/support/tickets/new?conversation_id=x' } } }
              ] } }] }
            ]
          }
        }
      ]

      update_instance = instance_double(ServiceBot::Actions::UpdateMessage, call: 'ok')
      expect(ServiceBot::Actions::UpdateMessage).to receive(:new) do |payload:|
        body = payload.dig(:body, 'GCHAT')
        expect(body['cards']).not_to be_empty

        sections = body['cards'].flat_map { |c| c.dig('card', 'sections') }

        expect(sections.size).to eq(2)

        widget_kinds = sections.flat_map { |s| Array(s['widgets']).map { |w| w.keys.first } }
        expect(widget_kinds).to eq(%w[decoratedText decoratedText buttonList])

        article_buttons = sections.flat_map { |s| Array(s['widgets']) }
                                  .filter_map { |w| w['buttonList'] }
                                  .flat_map { |bl| bl['buttons'] }
        expect(article_buttons.map { |b| b['text'] }).to eq(['📖 Steps to resolve VPN issues'])

        update_instance
      end

      described_class.call(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: false,
        disable_raise_ticket: true,
        experience_params: hwia_params
      )
    end

    it 'is a no-op when the message is missing (nothing to strip, nothing to PUT)' do
      expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)
      described_class.call(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        experience_params: { action_block: { payload: {} } }
      )
    end

    it 'is a no-op during partner migration' do
      allow(Current::PartnerMigration).to receive(:partner_migration_enabled?).and_return(true)
      expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)
      described_class.call(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        experience_params: experience_params
      )
    end

    it 'swallows unexpected errors so the feedback job does not get retried forever' do
      allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_raise(StandardError, 'boom')
      expect do
        described_class.call(
          channel_context: channel_context,
          trace_id: trace_id,
          group_scope: true,
          experience_params: experience_params
        )
      end.not_to raise_error
    end
  end

  describe 'stream_id normalization' do
    it 'strips the spaces/<x>/messages/ prefix from a full resource path' do
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
      expect(updater.send(:source_stream_id)).to eq(normalized_msg_id)
    end

    it 'is idempotent for an already-single-segment id' do
      params = experience_params.deep_dup
      params[:action_block][:payload][:message]['name'] = normalized_msg_id
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: params
      )
      expect(updater.send(:source_stream_id)).to eq(normalized_msg_id)
    end

    it 'returns blank input untouched (so call can short-circuit)' do
      params = experience_params.deep_dup
      params[:action_block][:payload][:message]['name'] = ''
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: params
      )
      expect(updater.send(:source_stream_id)).to eq('')
    end
  end

  describe '.call short-circuits' do
    it 'is a no-op when stream_id is blank (no PUT, log skip_no_stream_id)' do
      params = experience_params.deep_dup
      params[:action_block][:payload][:message]['name'] = ''
      expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)
      expect(Rails.logger).to receive(:info).with(/skip_no_stream_id/).at_least(:once)
      allow(Rails.logger).to receive(:debug)
      allow(Rails.logger).to receive(:info)
      described_class.call(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        experience_params: params
      )
    end

    it 'is a no-op when the source message has no card wrappers (skip_no_cards)' do
      params = experience_params.deep_dup
      params[:action_block][:payload][:message] = {
        'name' => full_resource_name,
        'text' => 'plain text only, no cards'
      }
      allow(Rails.logger).to receive(:debug)
      allow(Rails.logger).to receive(:info)
      expect(ServiceBot::Actions::UpdateMessage).not_to receive(:new)
      expect(Rails.logger).to receive(:info).with(/skip_no_cards/).at_least(:once)
      described_class.call(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        experience_params: params
      )
    end
  end

  describe '#card_wrappers_from_message (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'returns the cards array when only the legacy cards key is present' do
      msg = { 'cards' => [{ 'card' => { 'sections' => [] } }] }
      expect(updater.send(:card_wrappers_from_message, msg).size).to eq(1)
    end

    it 'returns [] when neither cardsV2 nor cards is present' do
      expect(updater.send(:card_wrappers_from_message, {})).to eq([])
    end
  end

  describe '#strip_card_wrapper! (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'noops when the wrapper has no card key' do
      wrapper = {}
      expect { updater.send(:strip_card_wrapper!, wrapper) }.not_to raise_error
    end

    it 'noops when the card has no sections (line 123)' do
      wrapper = { 'card' => { 'header' => { 'title' => 'X' } } }.with_indifferent_access
      expect { updater.send(:strip_card_wrapper!, wrapper) }.not_to raise_error
      expect(wrapper['card']).to eq('header' => { 'title' => 'X' })
    end

    it 'replaces section widgets with the filter_widgets result' do
      wrapper = {
        'card' => {
          'sections' => [
            { 'widgets' => [{ 'decoratedText' => { 'text' => 'keep' } }] }
          ]
        }
      }.with_indifferent_access
      updater.send(:strip_card_wrapper!, wrapper)
      expect(wrapper['card']['sections'].first['widgets'].size).to eq(1)
    end
  end

  describe '#filter_widgets (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'drops non-hash entries in the widget array' do
      result = updater.send(:filter_widgets, [nil, 'string-widget', { 'decoratedText' => {} }])
      expect(result).to eq([{ 'decoratedText' => {} }])
    end

    it 'keeps non-buttonList widgets intact' do
      widgets = [{ 'decoratedText' => { 'text' => 'hi' } }]
      expect(updater.send(:filter_widgets, widgets)).to eq(widgets)
    end
  end

  describe '#filter_button (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: true,
        experience_params: experience_params
      )
    end

    it 'returns the button as-is when not a Hash' do
      expect(updater.send(:filter_button, 'plain string')).to eq('plain string')
    end

    it 'keeps an openLink button that is NOT a raise-ticket link' do
      btn = { 'text' => 'Read', 'onClick' => { 'openLink' => { 'url' => 'https://example.com/articles/1' } } }
      allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:raise_ticket_link?).and_return(false)
      expect(updater.send(:filter_button, btn)).to eq(btn)
    end

    it 'drops a raise-ticket openLink when disable_raise_ticket is true' do
      btn = { 'text' => 'Create ticket', 'onClick' => { 'openLink' => { 'url' => 'https://example.com/support/tickets/new' } } }
      allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:raise_ticket_link?).and_return(true)
      expect(updater.send(:filter_button, btn)).to be_nil
    end

    it 'keeps a button with no openLink and no action.function (e.g. plain text button)' do
      btn = { 'text' => 'Plain', 'onClick' => { 'action' => {} } }
      expect(updater.send(:filter_button, btn)).to eq(btn)
    end

    it 'keeps a button whose action.function does NOT match the feedback fragment' do
      btn = { 'text' => 'Other', 'onClick' => { 'action' => { 'function' => 'FS_SOMETHING_ELSE' } } }
      expect(updater.send(:filter_button, btn)).to eq(btn)
    end
  end

  describe '#filter_button_list_widget (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'returns nil when there are no buttons in the list' do
      expect(updater.send(:filter_button_list_widget, { 'buttons' => [] })).to be_nil
    end

    it 'returns nil when every button is filtered away (e.g. all feedback)' do
      all_feedback = {
        'buttons' => [
          { 'onClick' => { 'action' => { 'function' => 'FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_X' } } }
        ]
      }
      expect(updater.send(:filter_button_list_widget, all_feedback)).to be_nil
    end
  end

  describe '#compact_empty_sections! (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'noops when wrapper has no card key' do
      wrappers = [{}]
      expect { updater.send(:compact_empty_sections!, wrappers) }.not_to raise_error
    end

    it 'noops when card has no sections' do
      wrappers = [{ 'card' => { 'header' => {} } }]
      expect { updater.send(:compact_empty_sections!, wrappers) }.not_to raise_error
    end

    it 'rejects sections whose widgets are blank' do
      wrappers = [
        {
          'card' => {
            'sections' => [
              { 'widgets' => [{ 'decoratedText' => { 'text' => 'keep' } }] },
              { 'widgets' => [] }
            ]
          }
        }
      ]
      updater.send(:compact_empty_sections!, wrappers)
      expect(wrappers.first['card']['sections'].size).to eq(1)
    end
  end

  describe '#build_gchat_body / #normalize_card_for_body (private)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it '#build_gchat_body returns nil when every card has empty sections' do
      wrappers = [{ 'card' => { 'sections' => [] } }]
      expect(updater.send(:build_gchat_body, wrappers)).to be_nil
    end

    it '#normalize_card_for_body preserves cardId when present alongside card' do
      wrapper = { 'cardId' => 'abc-123', 'card' => { 'sections' => [{ 'widgets' => [] }] } }
      out = updater.send(:normalize_card_for_body, wrapper)
      expect(out['cardId']).to eq('abc-123')
      expect(out['card']).to eq('sections' => [{ 'widgets' => [] }])
    end

    it '#normalize_card_for_body re-wraps a bare-card shape under a card key' do
      bare = { 'sections' => [{ 'widgets' => [] }] }
      out = updater.send(:normalize_card_for_body, bare)
      expect(out).to eq('card' => bare)
    end
  end

  describe '.new (line 27 -- experience_params coercion)' do
    it 'leaves @experience_params nil when nil is passed (does not raise on .with_indifferent_access)' do
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: nil
      )
      expect(updater.instance_variable_get(:@experience_params)).to be_nil
    end

    it 'wraps a plain Hash in HashWithIndifferentAccess so symbol/string dig works' do
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: { 'foo' => 'bar' }
      )
      ep = updater.instance_variable_get(:@experience_params)
      expect(ep).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(ep[:foo]).to eq('bar')
    end
  end

  describe '#source_message (line 87)' do
    it 'returns nil when @experience_params is nil' do
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: nil
      )
      expect(updater.send(:source_message)).to be_nil
    end

    it 'digs the message out of action_block.payload.message when present' do
      updater = described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
      expect(updater.send(:source_message)['name']).to eq(full_resource_name)
    end
  end

  describe '#strip_cards_from_source_message (lines 91-94, 96)' do
    let(:base_updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'returns nil when source_message is blank (logs strip_cards no_message)' do
      allow(base_updater).to receive(:source_message).and_return(nil)
      expect(Rails.logger).to receive(:debug).with(/strip_cards no_message/).at_least(:once)
      expect(base_updater.send(:strip_cards_from_source_message)).to be_nil
    end

    it 'deep_stringify_keys a symbol-keyed message before walking it (line 96)' do
      sym_msg = {
        name: full_resource_name,
        cardsV2: [
          { card: { sections: [{ widgets: [{ decoratedText: { text: 'keep' } }] }] } }
        ]
      }
      allow(base_updater).to receive(:source_message).and_return(sym_msg)
      result = base_updater.send(:strip_cards_from_source_message)
      expect(result).to be_a(Hash)
      expect(result['cards']).not_to be_empty
      expect(result['cards'].first['card']['sections']).not_to be_empty
    end
  end

  describe '#strip_card_wrapper! skips blank-widget sections (line 127)' do
    let(:updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'leaves a section with no widgets key alone (no NoMethodError on nil#each)' do
      wrapper = { 'card' => { 'sections' => [{ 'header' => 'X' }] } }.with_indifferent_access
      expect { updater.send(:strip_card_wrapper!, wrapper) }.not_to raise_error
      expect(wrapper['card']['sections'].first.to_h).to eq('header' => 'X')
    end

    it 'leaves a section with an explicitly empty widgets array alone' do
      wrapper = { 'card' => { 'sections' => [{ 'widgets' => [] }] } }.with_indifferent_access
      expect { updater.send(:strip_card_wrapper!, wrapper) }.not_to raise_error
      expect(wrapper['card']['sections'].first['widgets']).to eq([])
    end

    it 'continues iterating subsequent sections after a blank-widgets next' do
      wrapper = {
        'card' => {
          'sections' => [
            { 'header' => 'gap' },
            { 'widgets' => [{ 'decoratedText' => { 'text' => 'keep' } }] }
          ]
        }
      }.with_indifferent_access
      updater.send(:strip_card_wrapper!, wrapper)
      first, second = wrapper['card']['sections']
      expect(first.to_h).to eq('header' => 'gap')
      expect(second['widgets'].size).to eq(1)
    end
  end

  describe '.call rescue branch logging' do
    it 'logs the error class+message at error and swallows the exception cleanly' do
      allow(ServiceBot::Actions::UpdateMessage).to receive(:new).and_raise(RuntimeError, 'boom')
      expect(Rails.logger).to receive(:error).with(/\[ServiceBot::Gchat::FeedbackMessageUpdater\] RuntimeError: boom .*trace_id=/).once
      expect do
        described_class.call(
          channel_context: channel_context,
          trace_id: trace_id,
          group_scope: true,
          experience_params: experience_params
        )
      end.not_to raise_error
    end
  end

  describe '#strip_cards_from_source_message (line 96 false branch)' do
    let(:base_updater) do
      described_class.new(
        channel_context: channel_context,
        trace_id: trace_id,
        group_scope: true,
        disable_raise_ticket: false,
        experience_params: experience_params
      )
    end

    it 'leaves the message untouched when it does NOT respond_to(:deep_stringify_keys)' do
      duped = {
        'name' => full_resource_name,
        'cardsV2' => [{ 'card' => { 'sections' => [{ 'widgets' => [{ 'decoratedText' => { 'text' => 'keep' } }] }] } }]
      }
      allow(duped).to receive(:respond_to?).and_call_original
      allow(duped).to receive(:respond_to?).with(:deep_stringify_keys).and_return(false)

      source = double('SourceMessage', deep_dup: duped)
      allow(source).to receive(:blank?).and_return(false)
      allow(base_updater).to receive(:source_message).and_return(source)

      expect { base_updater.send(:strip_cards_from_source_message) }.not_to raise_error
    end

    it 'does NOT call deep_stringify_keys on a message that does not respond to it' do
      duped = {
        'name' => full_resource_name,
        'cardsV2' => []
      }
      allow(duped).to receive(:respond_to?).and_call_original
      allow(duped).to receive(:respond_to?).with(:deep_stringify_keys).and_return(false)
      expect(duped).not_to receive(:deep_stringify_keys)

      source = double('SourceMessage', deep_dup: duped)
      allow(source).to receive(:blank?).and_return(false)
      allow(base_updater).to receive(:source_message).and_return(source)

      base_updater.send(:strip_cards_from_source_message)
    end
  end
end
