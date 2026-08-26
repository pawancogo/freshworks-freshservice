# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::StaticActions::ShowMyTickets, type: :unit do
  include A3StaticActionParamsHelper
  include TicketHelper

  def msteams_dm_params(action_annotations: [])
    cc = {
      channel_type: 'MS_TEAMS',
      scope: 'DM',
      user_email: User.current.email,
      channel_unique_id: 'tenant-1',
      event_type: 'message_received',
      fs_request_id: 'fs-1',
      request_id: 'req-1'
    }
    static_action_base_params(
      message_source_type: 'SHOW_MY_TICKETS',
      action_annotations: action_annotations
    ).deep_merge(metadata: { channel_context: cc }, channel_context: cc)
  end

  before do
    @account.make_current
    @agent.make_current
    allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
    allow(Account.current).to receive(:msteams_v2_account?).and_return(true)
  end

  it 'uses dm_or_streaming_payload for DM scope when MS Teams streaming is on and tickets exist' do
    allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
    allow(BaseRedis).to receive(:get_key).and_return('stream-entity-1')
    allow(BaseRedis).to receive(:remove_key)

    ticket = {
      id: 54,
      human_display_id: 'SR-54',
      subject: 'VPN',
      description: 'd',
      created_at: '2026-04-24T04:53:27Z',
      url: 'https://example.com/t/54',
      status: { name: 'Open' },
      responder: {}
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }

    factory = instance_double(
      ServiceBot::Actions::MessagePayloadFactory,
      teams_streaming_payload: { stream: 1 }
    )
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(
        template: :agent_show_requested_tickets,
        context: hash_including(stream_id: 'stream-entity-1')
      )
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { stream: 1 }).and_return(
      instance_double(ServiceBot::Actions::PostMessage, call: true)
    )

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  def msteams_group_channel_context(overrides = {})
    {
      channel_type: 'MS_TEAMS',
      scope: 'GROUP',
      user_email: User.current.email,
      channel_unique_id: 'tenant-1',
      group_id: '99',
      event_type: 'message_received',
      fs_request_id: 'fs-1',
      request_id: 'req-1'
    }.merge(overrides)
  end

  it 'posts no_ticket_to_list to the group channel when show_my_tickets annotation has no ticket rows' do
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { body: { ch: :err } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(
        template: :text_message,
        template_params: { message: I18n.t('answer_bot.no_ticket_to_list') },
        context: hash_including(group_id: '99')
      )
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: { ch: :err } }).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: {}.to_json },
      response: { body: { output: { result: { tickets: [], total: 0 } } } }
    }
    cc = msteams_group_channel_context
    params = msteams_dm_params(action_annotations: [annotation]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)

    described_class.new(params: params).call
  end

  it 'posts agent_show_requested_tickets to the group channel from annotation rows (no DB)' do
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { body: { channel: 1 } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(
        template: :agent_show_requested_tickets,
        context: hash_including(group_id: '99')
      )
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: { channel: 1 } }).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    ticket = {
      id: 65,
      human_display_id: 'INC-65',
      subject: 'tets',
      description: 'x',
      created_at: '2026-04-25T01:52:28Z',
      url: 'https://example.com/support/tickets/65',
      status: { name: 'Open' },
      responder: {}
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 30 } } } }
    }

    cc = msteams_group_channel_context
    params = msteams_dm_params(action_annotations: [annotation]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)

    described_class.new(params: params).call
  end

  it 'posts the ticket card from annotation even when the Teams group is not mapped to an FS group' do
    allow(Account.current.servicebot_mappings.msteams).to receive(:find_by).with(external_group_id: '99').and_return(nil)

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { body: { channel: 1 } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :agent_show_requested_tickets)
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    ticket = { id: 65, human_display_id: 'INC-65', subject: 't', created_at: '2026-04-25T01:52:28Z', url: 'https://e/t/65', status: { name: 'Open' }, responder: {} }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }
    cc = msteams_group_channel_context
    params = msteams_dm_params(action_annotations: [annotation]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)

    described_class.new(params: params).call
  end

  it 'posts no_ticket_to_list when scope is GROUP but group_id is missing' do
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_channel_payload: { body: {} })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(
        template: :text_message,
        template_params: { message: I18n.t('answer_bot.no_ticket_to_list') }
      )
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: {}.to_json },
      response: { body: { output: { result: { tickets: [], total: 0 } } } }
    }
    cc = msteams_group_channel_context(group_id: nil)
    params = msteams_dm_params(action_annotations: [annotation]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)

    described_class.new(params: params).call
  end

  context 'when DM and there are no ticket rows in the annotation' do
    let(:annotation) do
      {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: {}.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
    end

    it 'posts an empty-list text message without DB ticket handlers' do
      expect(ServiceBot::Msteams::MyTickets).not_to receive(:new)
      expect(ServiceBot::Msteams::ShowAssignedTickets).not_to receive(:new)

      factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          context: kind_of(Hash),
          template: :text_message,
          template_params: { message: I18n.t('answer_bot.no_ticket_to_list') }
        )
      ).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: {} }).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
    end

    # Covers ticket_not_found_payload DM branch: MessagePayloadFactory#teams_dm_payload (implementation lines 62–66).
    it 'invokes teams_dm_payload on the factory for DM empty-list (non-group, non-streaming)' do
      factory = instance_spy(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: { dm: 1 } })
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: { dm: 1 } }).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call

      expect(factory).to have_received(:teams_dm_payload)
      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        hash_including(
          template: :text_message,
          template_params: { message: I18n.t('answer_bot.no_ticket_to_list') }
        )
      )
    end
  end

  it 'posts empty list when ticket_type is assigned and there are no rows' do
    expect(ServiceBot::Msteams::ShowAssignedTickets).not_to receive(:new)

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :text_message)
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'assigned' }.to_json },
      response: { body: { output: { result: { tickets: [], total: 0 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  it 'posts empty list when ticket_type is requested and there are no rows' do
    expect(ServiceBot::Msteams::MyTickets).not_to receive(:new)

    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(template: :text_message)
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [], total: 0 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  it 'posts requested-ticket adaptive card from annotation only (no MyTickets DB)' do
    expect(ServiceBot::Msteams::MyTickets).not_to receive(:new)
    post = instance_double(ServiceBot::Actions::PostMessage, call: true)
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: { x: 1 } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(
        template: :agent_show_requested_tickets,
        template_params: hash_including(:tickets, :meta, :message)
      )
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: { x: 1 } }).and_return(post)

    ticket = {
      id: 54,
      human_display_id: 'SR-54',
      subject: 'Data Backup',
      description: 'desc',
      created_at: '2026-04-24T04:53:27Z',
      url: 'https://example.com/support/tickets/54',
      icon_url: 'https://example.com/icon.png',
      status: { name: 'Open' },
      responder: { name: 'Agent A' }
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  it 'adds reply-to-ticket buttons when annotation ticket id matches a helpdesk ticket' do
    captured = nil
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
      captured = args[:template_params] if args[:template] == :agent_show_requested_tickets
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    end
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    helpdesk_ticket = create_ticket(requester_id: User.current.id)
    ticket = {
      id: helpdesk_ticket.display_id,
      human_display_id: helpdesk_ticket.human_display_id,
      subject: helpdesk_ticket.subject,
      description: 'desc',
      created_at: helpdesk_ticket.created_at.iso8601,
      url: "https://example.com/support/tickets/#{helpdesk_ticket.display_id}",
      status: { name: 'Open' },
      responder: {}
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call

    expect(captured[:tickets].first[:buttons]).to include(
      hash_including(
        action_id: 'FS_SERVICE_BOT_MSTEAMS_OPEN_CONVERSATION_FORM_IN_DM',
        title: 'conversation_reply',
        value: { ticket_id: helpdesk_ticket.display_id }
      )
    )
  end

  it 'does not add reply buttons for SHOW_MY_TICKETS when ticket_type is assigned' do
    captured = nil
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
      captured = args[:template_params] if args[:template] == :agent_show_requested_tickets
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    end
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    helpdesk_ticket = create_ticket(requester_id: User.current.id)
    ticket = {
      id: helpdesk_ticket.display_id,
      human_display_id: helpdesk_ticket.human_display_id,
      subject: helpdesk_ticket.subject,
      description: 'desc',
      created_at: helpdesk_ticket.created_at.iso8601,
      url: "https://example.com/support/tickets/#{helpdesk_ticket.display_id}",
      status: { name: 'Open' },
      responder: { name: 'Agent A' }
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'assigned' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call

    expect(captured[:tickets].first[:buttons]).to eq([])
  end

  it 'does not add reply buttons when message_source_type is not SHOW_MY_TICKETS' do
    captured = nil
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
      captured = args[:template_params] if args[:template] == :agent_show_requested_tickets
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    end
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    helpdesk_ticket = create_ticket(requester_id: User.current.id)
    ticket = {
      id: helpdesk_ticket.display_id,
      human_display_id: helpdesk_ticket.human_display_id,
      subject: helpdesk_ticket.subject,
      description: 'desc',
      created_at: helpdesk_ticket.created_at.iso8601,
      url: "https://example.com/support/tickets/#{helpdesk_ticket.display_id}",
      status: { name: 'Open' },
      responder: {}
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }
    params = msteams_dm_params(action_annotations: [annotation]).deep_merge(
      intent_params: {
        messages: [
          {
            type: 'text',
            message_source_type: 'KNOWLEDGE_SOURCE',
            message_content: { content: 'list' },
            action_annotations: [annotation]
          }
        ]
      }
    )

    described_class.new(params: params).call

    expect(captured[:tickets].first[:buttons]).to eq([])
  end

  it 'uses query_info / status from the annotation request for the requested-ticket headline' do
    captured = nil
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
      captured = args[:template_params] if args[:template] == :agent_show_requested_tickets
      instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    end
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    ticket = {
      id: 54,
      human_display_id: 'SR-54',
      subject: 'Data Backup',
      description: '',
      created_at: '2026-04-24T04:53:27Z',
      url: 'https://example.com/t/54',
      status: { name: 'Open' },
      responder: {}
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'requested', status: 'closed' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call

    expected_msg = I18n.t('answer_bot.tickets_show_message', user_name: User.current.first_name(strip: true), query_info: :closed)
    expect(captured[:message]).to eq(expected_msg)
  end

  it 'uses the same agent_show_requested_tickets card for assigned ticket_type (no ShowAssignedTickets DB)' do
    expect(ServiceBot::Msteams::ShowAssignedTickets).not_to receive(:new)
    post = instance_double(ServiceBot::Actions::PostMessage, call: true)
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: { x: 2 } })
    expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
      hash_including(
        template: :agent_show_requested_tickets,
        template_params: hash_including(:tickets, :meta, :message)
      )
    ).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: { body: { x: 2 } }).and_return(post)

    ticket = {
      id: 54,
      human_display_id: 'SR-54',
      subject: 'Data Backup',
      description: 'desc',
      created_at: '2026-04-24T04:53:27Z',
      url: 'https://example.com/support/tickets/54',
      icon_url: 'https://example.com/icon.png',
      status: { name: 'Open' },
      responder: { name: 'Agent A' }
    }
    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'assigned' }.to_json },
      response: { body: { output: { result: { tickets: [ticket], total: 1 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  it 'posts empty list when ticket_type is unknown and there are no rows' do
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'something_else' }.to_json },
      response: { body: { output: { result: { tickets: [], total: 0 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  it 'does not call MyTickets when ticket_type is unknown, user is not an agent, and there are no rows' do
    allow(User.current).to receive(:agent?).and_return(false)
    expect(ServiceBot::Msteams::MyTickets).not_to receive(:new)
    factory = instance_double(ServiceBot::Actions::MessagePayloadFactory, teams_dm_payload: { body: {} })
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(factory)
    expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

    annotation = {
      meta: { system_action_info: { id: 'show_my_tickets' } },
      request: { body: { ticket_type: 'something_else' }.to_json },
      response: { body: { output: { result: { tickets: [], total: 0 } } } }
    }

    described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
  end

  context 'V1 MS Teams account (msteams_v2_account? false)' do
    before { allow(Account.current).to receive(:msteams_v2_account?).and_return(false) }

    it 'sends an :agent_ticket_option card via V1::PostMessage with translations and query_info' do
      built = { 'channelId' => 1, 'override' => { 'MS_TEAMS' => {} } }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)

      expect(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        expect(kwargs[:template]).to eq(:agent_ticket_option)
        expect(kwargs[:to]).to eq(User.current.email)
        expect(kwargs[:values][:query_info]).to eq(:open)
        expect(kwargs[:values][:translations].keys).to include(:agent_option_message, :agent_option_sub_message, :assigned_to_me, :requested_by_me, :echo_assigned_to_me, :echo_requested_by_me)
        factory
      end
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { ticket_type: 'requested' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
    end

    it 'passes nil :to on V1 DM payload when user_email is absent (line 36 safe-nav)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { ticket_type: 'requested' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      params = msteams_dm_params(action_annotations: [annotation])
      params[:metadata][:channel_context] = params[:metadata][:channel_context].except(:user_email)
      params[:channel_context] = params[:channel_context].except(:user_email)

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :agent_ticket_option
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      described_class.new(params: params).call

      expect(captured_to).to be_nil
    end

    it 'passes nil :to when channel_context is nil (&. receiver else branch on line 36)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { ticket_type: 'requested' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      params = msteams_dm_params(action_annotations: [annotation])

      captured_to = nil
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: {})
      allow(ServiceBot::Message::PayloadFactory).to receive(:new) do |kwargs|
        captured_to = kwargs[:to] if kwargs[:template] == :agent_ticket_option
        factory
      end
      allow(ServiceBot::Actions::V1::PostMessage).to receive(:new).and_return(double(call: true))

      handler = described_class.new(params: params)
      allow(handler).to receive(:channel_context).and_return(nil)
      handler.call

      expect(captured_to).to be_nil
    end

    it 'sends :agent_ticket_option via V1::PostMessage in GROUP scope on V1 accounts (V1 always uses V1 collab path)' do
      built = { 'channelId' => 'v1-group', 'override' => {} }
      factory = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(template: :agent_ticket_option, to: User.current.email)
      ).and_return(factory)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))
      expect(ServiceBot::Actions::MessagePayloadFactory).not_to receive(:new)
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)

      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: {}.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      cc = msteams_group_channel_context
      params = msteams_dm_params(action_annotations: [annotation]).deep_merge(metadata: { channel_context: cc }, channel_context: cc)
      described_class.new(params: params).call
    end

    # Coverage: show_my_tickets.rb line 36 — `to: channel_context&.dig(:user_email)` in v1_dm_payload.
    it 'passes channel_context user_email as :to to PayloadFactory for v1 DM (covers line 36)' do
      built = { 'channelId' => 1 }
      pf = instance_double(ServiceBot::Message::PayloadFactory, call: built)
      expect(ServiceBot::Message::PayloadFactory).to receive(:new).with(
        hash_including(
          template: :agent_ticket_option,
          to: User.current.email,
          values: hash_including(:query_info, :translations)
        )
      ).and_return(pf)
      expect(ServiceBot::Actions::V1::PostMessage).to receive(:new).with(payload: built).and_return(double(call: true))

      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { ticket_type: 'requested' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      described_class.new(params: msteams_dm_params(action_annotations: [annotation])).call
    end
  end

  describe 'private helpers' do
    include ActiveSupport::Testing::TimeHelpers

    let(:handler) { described_class.new(params: msteams_dm_params(action_annotations: [])) }

    it 'returns :open from status when request status is not closed' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { status: 'open' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:open)
    end

    it 'returns :closed from status when request status is closed' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { status: 'closed' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:closed)
    end

    # Covers ShowMyTickets#status (implementation lines 65-66): Hash request.body
    # goes through BaseIntent#parse_json_body Hash branch, then :closed / :open from status.
    it 'returns :closed when request.body is a Hash with string status closed' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { 'status' => 'closed' } },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:closed)
    end

    it 'returns :pending when request.body is a Hash with status pending' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { 'status' => 'pending' } },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:pending)
    end

    it 'returns :open when request.body is a Hash without status (blank)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { 'ticket_type' => 'requested' } },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:open)
    end

    it 'returns :open when status is not a known filter keyword' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { status: 'unknown_status' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:open)
    end

    it 'returns :resolved when status is resolved (include? true branch)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: { status: 'resolved' }.to_json },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:resolved)
    end

    it 'parses JSON string request.body into annotation_request_body (parse_json_body String branch)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: '{"status":"closed"}' },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:annotation_request_body)[:status]).to eq('closed')
    end

    it 'treats non-Hash parsed request body as empty for annotation_request_body' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: [1, 2, 3] },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:annotation_request_body)).to eq({}.with_indifferent_access)
    end

    it 'annotation_request_body is empty when system_action_annotation is nil (safe-nav on request body)' do
      h = described_class.new(params: msteams_dm_params(action_annotations: []))
      expect(h.send(:system_action_annotation)).to be_nil
      expect(h.send(:annotation_request_body)).to eq({}.with_indifferent_access)
    end

    it 'returns :open when request has no body (parse_json_body receives nil)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: {},
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:open)
    end

    it 'returns :open when request.body is invalid JSON (parse_json_body rescues to nil)' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: '{not-json' },
        response: { body: { output: { result: { tickets: [], total: 0 } } } }
      }
      h = described_class.new(params: msteams_dm_params(action_annotations: [annotation]))
      expect(h.send(:status)).to eq(:open)
    end

    it 'formats requested_on with a year suffix when the ticket year differs from the current year' do
      travel_to(Time.zone.parse('2026-06-15 12:00:00')) do
        formatted = handler.send(:format_requested_on, '2024-05-01T14:30:00Z')
        expect(formatted).to match(/\b24\b/)
      end
    end

    it 'returns None when responder is not a hash and uses name when present' do
      expect(handler.send(:responder_name, nil)).to eq('None')
      expect(handler.send(:responder_name, 'not-a-hash')).to eq('None')
      expect(handler.send(:responder_name, { name: 'Jane' })).to eq('Jane')
    end

    it "returns None when responder hash has no name (|| 'None' branch)" do
      expect(handler.send(:responder_name, {})).to eq('None')
    end

    it 'formats requested_on with localized "at" and returns blank for empty input' do
      expect(handler.send(:format_requested_on, nil)).to eq('')
      formatted = handler.send(:format_requested_on, '2026-04-25T01:52:28Z')
      expect(formatted).to include(I18n.t('at'))
    end

  end

end
