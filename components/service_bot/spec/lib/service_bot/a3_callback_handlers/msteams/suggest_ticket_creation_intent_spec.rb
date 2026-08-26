# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::SuggestTicketCreationIntent, type: :unit do
  let(:channel_context) do
    {
      channel_type: 'ms_teams',
      scope: 'DM',
      conversation_id: 'conv-1',
      fs_request_id: 'fs-1',
      request_id: 'req-1',
      user_email: 'user@example.com'
    }
  end

  let(:base_params) do
    {
      product_ticket_id: +'conv-1',
      intent_params: {
        messages: [{ message_content: { content: +'<p>Need VPN</p>' } }],
        ticket_summary: { subject: +'VPN issue', description: +'Details here' }
      },
      metadata: { channel_context: channel_context }
    }.with_indifferent_access
  end

  let(:account) do
    instance_double(
      Account,
      id: 9,
      mee_msteams_streaming?: false,
      mee_msteams_copilot_dm?: false,
      msteams_v2_account?: true,
      features_included?: false
    )
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(instance_double(User, id: 1))
  end

  describe '#reply_to_id' do
    it 'returns reply_to_id from metadata channel_context' do
      p = base_params.deep_dup.tap do |x|
        x[:metadata][:channel_context] = channel_context.merge(reply_to_id: 'suggest-view-1')
      end
      expect(described_class.new(params: p).send(:reply_to_id)).to eq('suggest-view-1')
    end

    it 'returns nil when reply_to_id is absent' do
      expect(described_class.new(params: base_params).send(:reply_to_id)).to be_nil
    end

    it 'returns nil when metadata channel_context is blank (safe navigation)' do
      p = base_params.deep_dup.tap { |x| x[:metadata] = {} }
      expect(described_class.new(params: p).send(:reply_to_id)).to be_nil
    end

    it 'normalizes blank reply_to_id to nil via presence' do
      p = base_params.deep_dup.tap do |x|
        x[:metadata][:channel_context] = channel_context.merge(reply_to_id: '')
      end
      expect(described_class.new(params: p).send(:reply_to_id)).to be_nil
    end
  end

  describe '#suggest_ticket_template_params' do
    it 'sets channel_unique_id from channel_context#dig' do
      cc = channel_context.merge(channel_unique_id: 'ctx-tenant-42')
      p = base_params.deep_dup.tap { |x| x[:metadata][:channel_context] = cc }
      tpl = described_class.new(params: p).send(:suggest_ticket_template_params)
      expect(tpl[:channel_unique_id]).to eq('ctx-tenant-42')
    end

    it 'sets description to strip_tags of ticket_summary subject' do
      p = base_params.deep_dup
      p[:intent_params][:ticket_summary][:subject] = +'Issue <strong>VPN</strong>'
      tpl = described_class.new(params: p).send(:suggest_ticket_template_params)
      expect(tpl[:description]).to eq('Issue VPN')
    end

    it 'sets channel_unique_id to nil when channel_context has no channel_unique_id' do
      cc = channel_context.except(:channel_unique_id)
      p = base_params.deep_dup.tap { |x| x[:metadata][:channel_context] = cc }
      tpl = described_class.new(params: p).send(:suggest_ticket_template_params)
      expect(tpl[:channel_unique_id]).to be_nil
    end

    it 'sets description to empty string when ticket_summary subject is blank' do
      p = base_params.deep_dup
      p[:intent_params][:ticket_summary] = { subject: +'', description: +'body only' }
      tpl = described_class.new(params: p).send(:suggest_ticket_template_params)
      expect(tpl[:description]).to eq('')
    end

    it 'sets channel_unique_id and strip_tags description together (same hash as #call path)' do
      cc = channel_context.merge(channel_unique_id: 'tenant-for-cover')
      p = base_params.deep_dup.tap do |x|
        x[:metadata][:channel_context] = cc
        x[:intent_params][:ticket_summary][:subject] = +'VPN <b>access</b>'
      end
      tpl = described_class.new(params: p).send(:suggest_ticket_template_params)
      expect(tpl[:channel_unique_id]).to eq('tenant-for-cover')
      expect(tpl[:description]).to eq('VPN access')
    end
  end

  describe '#call' do
    it 'stores ticket summary in redis when summary and conversation_id are present' do
      handler = instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true)
      expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).with(
        params: hash_including(
          context: hash_including(conversation_id: 'conv-1'),
          messages: hash_including(subject: 'VPN issue', conversation_summary: 'Details here')
        )
      ).and_return(handler)

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_dm_payload: { body: { MS_TEAMS: { type: 'ADAPTIVE_CARD' } } }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: base_params).call
    end

    context 'when reply_to_id is present' do
      before do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))
      end

      it 'invokes TeamsHooks with DM card payload merged with view_id (DM scope)' do
        reply_id = 'msteams-adaptive-view-dm'
        params = base_params.deep_dup.tap do |p|
          p[:metadata][:channel_context] = channel_context.merge(reply_to_id: reply_id)
        end

        dm_card = { realm: 'ms_teams', body: { 'MS_TEAMS' => { card: 1 } } }
        factory = instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          teams_dm_payload: dm_card,
          teams_channel_payload: { realm: 'ms_teams', body: { 'MS_TEAMS' => { channel: 1 } } }
        )
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

        hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
        expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(
          payload: dm_card.merge(view_id: reply_id)
        ).and_return(hooks)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: params).call
      end

      it 'invokes TeamsHooks with channel card payload merged with view_id (GROUP scope)' do
        reply_id = 'msteams-adaptive-view-group'
        cc = channel_context.merge(scope: 'GROUP', reply_to_id: reply_id)
        params = base_params.deep_dup.tap { |p| p[:metadata][:channel_context] = cc }

        ch_card = { realm: 'ms_teams', group_id: 'g1', body: { 'MS_TEAMS' => { card: 2 } } }
        factory = instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          teams_dm_payload: { dm: 1 },
          teams_channel_payload: ch_card
        )
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)

        hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)
        expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(
          payload: ch_card.merge(view_id: reply_id)
        ).and_return(hooks)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: params).call
      end
    end

    context 'when reply_to_id is blank' do
      it 'posts via PostMessage and does not invoke TeamsHooks' do
        handler = instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true)
        expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).and_return(handler)

        factory = instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          teams_dm_payload: { body: { MS_TEAMS: { type: 'ADAPTIVE_CARD' } } }
        )
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        post = instance_double(ServiceBot::Actions::PostMessage, call: true)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post)
        expect(ServiceBot::Actions::TeamsHooks).not_to receive(:new)

        described_class.new(params: base_params).call
      end
    end

    it 'skips redis store when ticket_summary is blank' do
      params = base_params.deep_dup
      params[:intent_params].delete(:ticket_summary)

      expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).not_to receive(:new)

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end

    it 'does not error when ticket_summary is explicitly nil (A3 UNKNOWN suggest-ticket flow)' do
      params = base_params.deep_dup
      params[:intent_params][:ticket_summary] = nil

      expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).not_to receive(:new)

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      expect { described_class.new(params: params).call }.not_to raise_error
    end

    it 'posts teams_channel_payload in GROUP scope' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      cc = channel_context.merge(scope: 'GROUP')
      params = {
        product_ticket_id: 'conv-1',
        intent_params: base_params[:intent_params],
        metadata: { channel_context: cc }
      }.with_indifferent_access

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_channel_payload: { ch: 1 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      post = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: 1 }).and_return(post)

      described_class.new(params: params).call
    end

    it 'uses strip_tags fallback message and trace from channel_context when fields are sparse' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      sparse = base_params.deep_dup
      sparse[:intent_params][:messages][0][:message_content][:content] = +''
      sparse[:intent_params].delete(:ticket_summary)

      mutable_raise_msg = +I18n.t('answer_bot.templates.raise_a_ticket_message')
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('answer_bot.templates.raise_a_ticket_message').and_return(mutable_raise_msg)

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: kind_of(Hash),
        template: :simple_message_msteams,
        template_params: hash_including(
          message: mutable_raise_msg,
          trace_id: 'req-1'
        )
      ).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: sparse).call
    end

    it 'uses dm_or_streaming_payload when DM scope and mee_msteams_streaming is enabled' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      allow(account).to receive(:mee_msteams_streaming?).and_return(true)
      allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
      allow(BaseRedis).to receive(:remove_key)

      factory = instance_double(
        ServiceBot::Actions::MessagePayloadFactory,
        teams_streaming_payload: { stream: 1 }
      )
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: base_params.deep_dup).call
    end

    it 'includes channel_unique_id in template params when present in channel_context' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      cc = channel_context.merge(channel_unique_id: 'tenant-uuid-1')
      params = base_params.deep_dup.tap { |p| p[:metadata][:channel_context] = cc }

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: kind_of(Hash),
        template: :simple_message_msteams,
        template_params: hash_including(channel_unique_id: 'tenant-uuid-1')
      ).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end

    it 'skips redis store when conversation_id is blank (|| short-circuit second operand)' do
      expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).not_to receive(:new)

      params = base_params.deep_dup.tap do |p|
        p[:metadata][:channel_context] = channel_context.merge(conversation_id: '')
        p[:product_ticket_id] = nil
      end

      handler = described_class.new(params: params)
      allow(handler).to receive(:conversation_id).and_return('')

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      handler.call
    end

    it 'uses fs_request_id for trace when request_id is blank (|| second branch)' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      cc = channel_context.except(:request_id).merge(fs_request_id: 'fs-only-trace')
      params = base_params.deep_dup.tap { |p| p[:metadata][:channel_context] = cc }

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: kind_of(Hash),
        template: :simple_message_msteams,
        template_params: hash_including(trace_id: 'fs-only-trace')
      ).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end

    it 'passes nil channel_unique_id in template params when metadata channel_context omits it' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      cc = channel_context.except(:channel_unique_id)
      params = base_params.deep_dup.tap { |p| p[:metadata][:channel_context] = cc }

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: kind_of(Hash),
        template: :simple_message_msteams,
        template_params: hash_including(channel_unique_id: nil)
      ).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end

    it 'strips HTML from ticket_summary subject into description (strip_tags branch)' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      params = base_params.deep_dup
      raw_subject = +'VPN <em>issue</em>'
      params[:intent_params][:ticket_summary][:subject] = raw_subject

      stripped = ActionController::Base.helpers.strip_tags(raw_subject.dup)
      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: kind_of(Hash),
        template: :simple_message_msteams,
        template_params: hash_including(description: stripped)
      ).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call

      expect(stripped).not_to include('<')
    end

    it 'description is blank when ticket_summary subject is blank' do
      allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
        .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

      params = base_params.deep_dup
      params[:intent_params][:ticket_summary] = { subject: +'', description: +'only desc' }

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: {})
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: kind_of(Hash),
        template: :simple_message_msteams,
        template_params: hash_including(description: '')
      ).and_return(factory)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: params).call
    end

    context 'MS Teams V1 account (DM uses V1 collab POST)' do
      before { allow(account).to receive(:msteams_v2_account?).and_return(false) }

      it 'posts DM via V1::PostMessage and :a3_msteams_suggest_ticket_creation PayloadFactory' do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

        built = { 'channelId' => 123 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          expect(kwargs[:template]).to eq(:a3_msteams_suggest_ticket_creation)
          expect(kwargs[:to]).to eq('user@example.com')
          v = kwargs[:values]
          expect(v[:show_raise_ticket]).to be true
          expect(v[:action_id]).to eq('FS_SERVICE_BOT_MSTEAMS_CREATE_ADMISSIONS_TICKET')
          expect(v[:trace_id]).to eq('req-1')
          expect(v[:conversation_id]).to eq('conv-1')
          pf
        end
        expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: base_params).call
      end

      it 'passes nil :to on V1 suggest_ticket_payload when user_email is absent (line 56 safe-nav)' do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

        p = base_params.deep_dup
        p[:metadata][:channel_context] = p[:metadata][:channel_context].except(:user_email)

        captured_to = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_to = kwargs[:to] if kwargs[:template] == :a3_msteams_suggest_ticket_creation
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        described_class.new(params: p).call

        expect(captured_to).to be_nil
      end

      it 'passes nil :to when channel_context is nil (&. receiver else branch; dm_scope? still uses params metadata)' do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

        captured_to = nil
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: {})
        allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
          captured_to = kwargs[:to] if kwargs[:template] == :a3_msteams_suggest_ticket_creation
          pf
        end
        allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

        handler = described_class.new(params: base_params)
        allow(handler).to receive(:channel_context).and_return(nil)
        handler.call

        expect(captured_to).to be_nil
      end

      it 'GROUP scope still uses V2 PostMessage and teams_channel_payload' do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

        cc = channel_context.merge(scope: 'GROUP')
        params = {
          product_ticket_id: 'conv-1',
          intent_params: base_params[:intent_params],
          metadata: { channel_context: cc }
        }.with_indifferent_access

        factory = instance_double(
          ServiceBot::Actions::MessagePayloadFactory,
          teams_channel_payload: { ch: 1 }
        )
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { ch: 1 }).and_return(double(call: true))
        expect(ServiceBot::Actions::V1::PostMessage).not_to receive(:new)
        expect(ServiceBot::Message::PayloadFactory).not_to receive(:new)

        described_class.new(params: params).call
      end

      # Coverage: suggest_ticket_creation_intent.rb line 43 — `to: channel_context&.dig(:user_email)` in v1_dm_suggest_ticket_payload.
      it 'passes channel_context user_email as :to for V1 :a3_msteams_suggest_ticket_creation (covers line 43)' do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

        built = { 'channelId' => 555 }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(template: :a3_msteams_suggest_ticket_creation, to: 'user@example.com')
        ).and_return(pf)
        expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

        described_class.new(params: base_params).call
      end

      # Branch coverage for suggest_ticket_creation_intent.rb:43 — safe-nav else-branch
      # of `channel_context&.dig(:user_email)` when metadata.channel_context is nil.
      # `suggest_ticket_payload` is gated by `v2_account?` (not `dm_scope?`), so the V1
      # payload still builds; `post_action_class` requires `dm_scope?` true so the post
      # falls through to V2 PostMessage (this asymmetry matches existing source behavior).
      it 'passes nil :to for V1 suggest-ticket payload when metadata.channel_context is missing (covers safe-nav else-branch on line 43)' do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))

        bare = {
          product_ticket_id: 'conv-1',
          intent_params: {
            messages: [{ message_content: { content: 'Need VPN' } }],
            ticket_summary: { subject: 'VPN issue', description: 'Details' }
          }
        }.with_indifferent_access

        built = { 'channelId' => 'nil-cc' }
        pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
        expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
          hash_including(
            template: :a3_msteams_suggest_ticket_creation,
            to: nil,
            params: hash_including(channel_context: {})
          )
        ).and_return(pf)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

        described_class.new(params: bare).call
      end
    end

    context 'when reply_to_id is set (adaptive card update via TeamsHooks)' do
      before do
        allow(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new)
          .and_return(instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true))
      end

      it 'uses TeamsHooks with teams_dm_payload and view_id in DM scope (lines 11–12, 35)' do
        cc = channel_context.merge(reply_to_id: 'root-view-1')
        rp = base_params.deep_dup.tap { |p| p[:metadata][:channel_context] = cc }

        merged = { body: { MS_TEAMS: { type: 'X' } } }
        factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: merged)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)

        expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(payload: merged.merge(view_id: 'root-view-1')).and_return(hooks)
        expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

        described_class.new(params: rp).call
      end

      it 'uses teams_channel_payload for card replace in GROUP scope (line 34)' do
        cc = channel_context.merge(scope: 'GROUP', group_id: '9', reply_to_id: 'g-view-1')
        rp = {
          product_ticket_id: 'conv-1',
          intent_params: base_params[:intent_params],
          metadata: { channel_context: cc }
        }.with_indifferent_access

        ch = { body: { ch: 1 } }
        factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: ch)
        allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
        hooks = instance_double(ServiceBot::Actions::TeamsHooks, call: true)

        expect(ServiceBot::Actions::TeamsHooks).to receive(:new).with(payload: ch.merge(view_id: 'g-view-1')).and_return(hooks)

        described_class.new(params: rp).call
      end
    end
  end
end
