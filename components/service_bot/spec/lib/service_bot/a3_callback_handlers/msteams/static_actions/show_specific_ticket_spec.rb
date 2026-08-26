# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowSpecificTicket, type: :unit do
  include A3StaticActionParamsHelper
  include TicketHelper

  def msteams_channel_context(scope: 'DM')
    {
      channel_type: 'MS_TEAMS',
      scope: scope,
      user_email: User.current.email,
      channel_unique_id: 'tenant-1',
      event_type: 'message_received',
      fs_request_id: 'fs-1',
      request_id: 'req-1',
      group_id: '99'
    }
  end

  # Mirrors A3: ticket row lives in system_action annotation response body (TicketApprovalsData).
  def params_for_show_specific(ticket_hash_or_nil, scope: 'DM')
    cc = msteams_channel_context(scope: scope)
    response_body =
      if ticket_hash_or_nil.nil?
        { output: { result: {} } }
      else
        { output: { result: { ticket: ticket_hash_or_nil } } }
      end
    annotation = {
      meta: { system_action_info: { id: 'show_specific_ticket' } },
      request: { body: '{}' },
      response: { body: response_body }
    }
    static_action_base_params(
      message_source_type: 'SHOW_SPECIFIC_TICKET',
      message_content: 'View ticket',
      action_annotations: [annotation]
    ).deep_merge(metadata: { channel_context: cc }, channel_context: cc)
  end

  before do
    @account.make_current
    @agent.make_current
    allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
    allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
  end

  it 'posts ticket_card with teams_dm_payload when scope is DM and annotation has a ticket' do
    ticket = sample_ticket_data(
      id: 1,
      human_display_id: 'INC-1',
      description: 'Details here',
      due_by: '2026-04-24T12:00:00Z'
    )
    params = params_for_show_specific(ticket, scope: 'DM')

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: { 'MS_TEAMS' => {} } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :ticket_card, template_params: hash_including(:ticket, :meta, :buttons))
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(
      payload: { body: { 'MS_TEAMS' => {} } }
    ).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    described_class.new(params: params).call
  end

  it 'adds reply-to-ticket buttons for SHOW_SPECIFIC_TICKET when helpdesk ticket exists' do
    captured = nil
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
      captured = args[:template_params] if args[:template] == :ticket_card
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    end
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    helpdesk_ticket = create_ticket(requester_id: User.current.id)
    ticket = sample_ticket_data(
      id: helpdesk_ticket.display_id,
      human_display_id: helpdesk_ticket.human_display_id,
      subject: helpdesk_ticket.subject,
      description: 'Details here',
      due_by: '2026-05-25T08:11:40Z'
    )
    params = params_for_show_specific(ticket, scope: 'DM')

    described_class.new(params: params).call

    expect(captured[:buttons]).to include(
      hash_including(
        action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM',
        title: 'conversation_reply',
        value: { ticket_id: helpdesk_ticket.display_id }
      )
    )
  end

  it 'posts ticket_card with teams_channel_payload when scope is GROUP and annotation has a ticket' do
    ticket = sample_ticket_data(id: 2, human_display_id: 'INC-2', description: 'Group body')
    params = params_for_show_specific(ticket, scope: 'GROUP')

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { body: { ch: 1 } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :ticket_card)
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: { ch: 1 } }).and_return(
      instance_double(ServiceBot::Actions::PostMessage, call: true)
    )

    described_class.new(params: params).call
  end

  it 'posts ticket_not_found via DM payload when no ticket is present in the annotation body' do
    params = params_for_show_specific(nil, scope: 'DM')

    captured = nil
    expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
      captured = args[:payload].with_indifferent_access
      double(call: true)
    end

    described_class.new(params: params).call

    expect(captured.dig(:body, 'MS_TEAMS')).to be_present
  end

  it 'posts ticket_not_found via channel payload when scope is GROUP and no ticket is present' do
    params = params_for_show_specific(nil, scope: 'GROUP')

    captured = nil
    expect(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
      captured = args[:payload].with_indifferent_access
      double(call: true)
    end

    described_class.new(params: params).call

    expect(captured.dig(:body, 'MS_TEAMS')).to be_present
  end

  it 'uses dm_or_streaming_payload for DM ticket card when MS Teams streaming is on' do
    allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
    allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
    allow(BaseRedis).to receive(:remove_key)

    ticket = sample_ticket_data(id: 3, human_display_id: 'INC-3', description: 'Streamed')
    params = params_for_show_specific(ticket, scope: 'DM')

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_streaming_payload: { st: 1 })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :ticket_card, context: hash_including(stream_id: 'stream-entity-1'))
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { st: 1 }).and_return(
      instance_double(ServiceBot::Actions::PostMessage, call: true)
    )

    described_class.new(params: params).call
  end

  context 'V1 MS Teams account (msteams_v2_account? false)' do
    before { allow(Account.current).to receive(:msteams_v2_account?).and_return(false) }

    it 'sends a :ticket_card via V1::PostMessage when ticket is present in DM' do
      ticket = sample_ticket_data(id: 9, human_display_id: 'INC-9', description: 'd', due_by: '2026-04-24T12:00:00Z')
      params = params_for_show_specific(ticket, scope: 'DM')

      built = { 'channelId' => 1, 'override' => { 'MS_TEAMS' => {} } }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:ticket_card)
        expect(kwargs[:to]).to eq(User.current.email)
        expect(kwargs[:values]).to include(:ticket, :meta, :translations)
        expect(kwargs[:values][:ticket][:human_display_id]).to eq('INC-9')
        expect(kwargs[:values][:translations].keys).to include(:status, :priority, :due_by, :reply, :submit)
        factory
      end
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    it 'sends a :simple_message_text via V1::PostMessage when no ticket is present in DM' do
      params = params_for_show_specific(nil, scope: 'DM')

      built = { 'channelId' => 1 }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:simple_message_text)
        expect(kwargs[:values]).to eq(message: I18n.t('answer_bot.ticket_not_found'))
        factory
      end
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    it 'passes nil :to on V1 ticket_card when user_email is absent (line 37 safe-nav)' do
      ticket = sample_ticket_data(id: 9, human_display_id: 'INC-9', description: 'd', due_by: '2026-04-24T12:00:00Z')
      params = params_for_show_specific(ticket, scope: 'DM')
      params[:metadata][:channel_context] = params[:metadata][:channel_context].except(:user_email)
      params[:channel_context] = params[:channel_context].except(:user_email)

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :ticket_card
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to on V1 ticket_not_found payload when user_email is absent (line 54 safe-nav)' do
      params = params_for_show_specific(nil, scope: 'DM')
      params[:metadata][:channel_context] = params[:metadata][:channel_context].except(:user_email)
      params[:channel_context] = params[:channel_context].except(:user_email)

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :simple_message_text
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to on V1 ticket_card when channel_context is nil (&. receiver else branch on line 37)' do
      ticket = sample_ticket_data(id: 9, human_display_id: 'INC-9', description: 'd', due_by: '2026-04-24T12:00:00Z')
      params = params_for_show_specific(ticket, scope: 'DM')

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :ticket_card
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      handler = described_class.new(params: params)
      allow(handler).to receive(:channel_context).and_return(nil)
      handler.call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to on V1 ticket_not_found when channel_context is nil (&. receiver else branch on line 54)' do
      params = params_for_show_specific(nil, scope: 'DM')

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :simple_message_text
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      handler = described_class.new(params: params)
      allow(handler).to receive(:channel_context).and_return(nil)
      handler.call

      expect(captured_to).to be_nil
    end

    it 'sends :ticket_card via V1::PostMessage in GROUP scope on V1 accounts (V1 always uses V1 collab path)' do
      ticket = sample_ticket_data(id: 10, human_display_id: 'INC-10', description: 'g')
      params = params_for_show_specific(ticket, scope: 'GROUP')

      built = { 'channelId' => 'v1-group-ticket' }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(template: :ticket_card, to: User.current.email)
      ).and_return(factory)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      described_class.new(params: params).call
    end

    # Coverage: show_specific_ticket.rb line 37 — `to: channel_context&.dig(:user_email)` in v1_dm_payload.
    it 'passes channel_context user_email as :to for V1 :ticket_card (covers line 37)' do
      ticket = sample_ticket_data(id: 11, human_display_id: 'INC-11', description: 'd')
      params = params_for_show_specific(ticket, scope: 'DM')

      built = { 'channelId' => 'tc' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(template: :ticket_card, to: User.current.email)
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end

    # Coverage: show_specific_ticket.rb line 54 — `to: channel_context&.dig(:user_email)` in v1_ticket_not_found_payload.
    it 'passes channel_context user_email as :to for V1 ticket-not-found message (covers line 54)' do
      params = params_for_show_specific(nil, scope: 'DM')

      built = { 'channelId' => 'nf' }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :simple_message_text,
          to: User.current.email,
          values: { message: I18n.t('answer_bot.ticket_not_found') }
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      described_class.new(params: params).call
    end
  end

  it 'uses dm_or_streaming_payload for ticket_not_found when DM streaming is on' do
    allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
    allow(BaseRedis).to receive(:get_key).and_return('stream-entity-2')
    allow(BaseRedis).to receive(:remove_key)

    params = params_for_show_specific(nil, scope: 'DM')

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_streaming_payload: { nf: 1 })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :text_message, context: hash_including(stream_id: 'stream-entity-2'))
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { nf: 1 }).and_return(
      instance_double(ServiceBot::Actions::PostMessage, call: true)
    )

    described_class.new(params: params).call
  end
end
