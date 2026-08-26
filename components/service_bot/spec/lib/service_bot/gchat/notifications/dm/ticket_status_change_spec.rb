# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::TicketStatusChange, type: :unit do
  include TicketHelper

  let(:pending) { Ticket::TicketField::TicketStatus::PENDING }
  let(:resolved) { Ticket::TicketField::TicketStatus::RESOLVED }

  before do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    @agent.make_current
    allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: false)
  end

  describe '#initialize' do
    it 'stores the params' do
      params = { object_id: 1, options: { doer_id: @agent.id } }
      notifier = described_class.new(params: params)
      expect(notifier.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    it 'posts status change when requester differs from doer' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      @requester.make_current
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
        }
      )
      expect(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: true))
      notifier.call
    end

    it 'skips PostMessage when doer is the requester' do
      ticket = create_ticket({ status: 2, requester_id: @agent.id })
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } }
        }
      )
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      notifier.call
    end

    it 'returns nil when ticket is not found (nil object_id)' do
      notifier = described_class.new(
        params: { object_id: nil, options: { doer_id: @agent.id, model_changes: {} } }
      )
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      expect(notifier.call).to be_nil
    end

    it 'returns nil when ticket is not found (invalid object_id)' do
      notifier = described_class.new(
        params: { object_id: -999, options: { doer_id: @agent.id, model_changes: {} } }
      )
      expect(ServiceBot::Actions::PostMessage).not_to receive(:new)
      expect(notifier.call).to be_nil
    end
  end

  describe '#ticket_status_change_payload (private)' do
    it 'uses VA template with gchatTicketStatusChange card for non-thread mode' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      @requester.make_current
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
        }
      )
      body = notifier.send(:ticket_status_change_payload).dig(:body, 'GCHAT')
      expect(body['cards'].first['cardId']).to eq('gchatTicketStatusChange')
      tp = notifier.send(:template_params)
      expected_text = I18n.t(
        'answer_bot.gchat.ticket_status_change',
        doer: tp[:doer_name],
        from_value: tp[:from_status],
        to_value: tp[:to_status]
      )
      expect(body['text']).to eq('')
      expect(body['cards'].first['card']['sections'][0]['widgets'][0]['textParagraph']['text']).to eq(expected_text)
    end

    context 'when moving to a resolved status' do
      it 'uses resolved copy in VA template' do
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        @requester.make_current
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } }
          }
        )
        body = notifier.send(:ticket_status_change_payload).dig(:body, 'GCHAT')
        expect(body['cards'].first['cardId']).to eq('gchatTicketStatusChange')
        tp = notifier.send(:template_params)
        expected_text = I18n.t('answer_bot.gchat.ticket_resolved', status: tp[:to_status])
        expect(body['text']).to eq('')
        expect(body['cards'].first['card']['sections'][0]['widgets'][0]['textParagraph']['text']).to eq(expected_text)
      end
    end

    context 'when gchat dm thread support is enabled' do
      it 'uses gen AI template with gchatGenAiTicketNotification card' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        ServicebotThread.create!(
          user_id: @requester.id,
          threadable: ticket,
          channel: 'gchat',
          thread_id: 'thr-1',
          scope: 'dm_scope'
        )
        @requester.make_current
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
          }
        )
        body = notifier.send(:ticket_status_change_payload).dig(:body, 'GCHAT')
        expect(body['cards'].first['cardId']).to eq('gchatGenAiTicketNotification')
      end

      it 'includes reference_id when no existing gchat thread' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        ticket = create_ticket({ status: 2, requester_id: @requester.id })
        @requester.make_current
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
          }
        )
        payload = notifier.send(:ticket_status_change_payload)
        expect(payload[:reference_id]).to be_present
      end
    end
  end

  describe '#ticket (private)' do
    it 'finds the ticket by object_id' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: {} } }
      )
      expect(notifier.send(:ticket)).to eq(ticket)
    end

    it 'returns nil for non-existent object_id' do
      notifier = described_class.new(
        params: { object_id: -1, options: { doer_id: @agent.id, model_changes: {} } }
      )
      expect(notifier.send(:ticket)).to be_nil
    end

    it 'is memoized' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: {} } }
      )
      first = notifier.send(:ticket)
      second = notifier.send(:ticket)
      expect(first).to equal(second)
    end
  end

  describe '#channel_context (private)' do
    it 'returns user_email and GCHAT channel_type' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      @requester.make_current
      notifier = described_class.new(
        params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: {} } }
      )
      ctx = notifier.send(:channel_context)
      expect(ctx[:user_email]).to eq(@requester.email)
      expect(ctx[:channel_type]).to eq('GCHAT')
    end
  end

  describe '#doer (private)' do
    it 'returns the user matching doer_id' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: {} } }
      )
      expect(notifier.send(:doer)).to eq(@agent)
    end

    it 'falls back to system_user_from_cache when doer_id is invalid' do
      system_user = @account.system_user_from_cache
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: { object_id: ticket.id, options: { doer_id: -999, model_changes: {} } }
      )
      expect(notifier.send(:doer)).to eq(system_user)
    end

    it 'is memoized' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: { object_id: ticket.id, options: { doer_id: @agent.id, model_changes: {} } }
      )
      first = notifier.send(:doer)
      second = notifier.send(:doer)
      expect(first).to equal(second)
    end
  end

  describe '#closing_status? (private)' do
    it 'returns true when to_status is a resolved status' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [2, resolved] } }
        }
      )
      expect(notifier.send(:closing_status?)).to be true
    end

    it 'returns false when to_status is not a resolved status' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [2, pending] } }
        }
      )
      expect(notifier.send(:closing_status?)).to be false
    end

    it 'returns false when model_changes has no status key' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: {} }
        }
      )
      expect(notifier.send(:closing_status?)).to be false
    end
  end

  describe '#template_params (private)' do
    it 'returns hash with doer_name, buttons, and closing_status' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      @requester.make_current
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
        }
      )
      tp = notifier.send(:template_params)
      expect(tp).to have_key(:doer_name)
      expect(tp[:doer_name]).to eq(@agent.name)
      expect(tp).to have_key(:buttons)
      expect(tp).to have_key(:closing_status)
    end

    it 'is memoized' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      @requester.make_current
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
        }
      )
      first = notifier.send(:template_params)
      second = notifier.send(:template_params)
      expect(first).to equal(second)
    end
  end

  describe '#gen_ai_template_params (private)' do
    let(:ticket) { create_ticket({ status: 2, requester_id: @requester.id }) }

    before { @requester.make_current }

    context 'when closing_status? is false' do
      it 'uses ticket_status_change i18n message with doer name' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
          }
        )
        gtp = notifier.send(:gen_ai_template_params)
        tp = notifier.send(:template_params)
        expect(gtp[:message]).to eq(
          I18n.t('answer_bot.gchat.ticket_status_change', doer: @agent.name, from_value: tp[:from_status], to_value: tp[:to_status])
        )
        expect(gtp).to have_key(:parent_thread)
        expect(gtp).to have_key(:ticket_reference)
      end
    end

    context 'when closing_status? is true' do
      it 'uses ticket_resolved i18n message' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, resolved] } }
          }
        )
        gtp = notifier.send(:gen_ai_template_params)
        tp = notifier.send(:template_params)
        expect(gtp[:message]).to eq(
          I18n.t('answer_bot.gchat.ticket_resolved', status: tp[:to_status])
        )
      end
    end

    context 'when an existing gchat thread is present' do
      it 'sets parent_thread to true' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        ServicebotThread.create!(
          user_id: @requester.id,
          threadable: ticket,
          channel: 'gchat',
          thread_id: 'thr-existing',
          scope: 'dm_scope'
        )
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
          }
        )
        gtp = notifier.send(:gen_ai_template_params)
        expect(gtp[:parent_thread]).to be true
      end
    end

    context 'when no existing gchat thread' do
      it 'sets parent_thread to false' do
        allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: true)
        notifier = described_class.new(
          params: {
            object_id: ticket.id,
            options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
          }
        )
        gtp = notifier.send(:gen_ai_template_params)
        expect(gtp[:parent_thread]).to be false
      end
    end
  end

  describe '#buttons (private)' do
    it 'asks ButtonsHelper for conversation, property, and approval actions' do
      ticket = create_ticket({ status: 2, requester_id: @requester.id })
      notifier = described_class.new(
        params: {
          object_id: ticket.id,
          options: { doer_id: @agent.id, model_changes: { status: [ticket.status, pending] } }
        }
      )
      helper_double = instance_double(ServiceBot::Actions::ButtonsHelper, construct_buttons_list: [])
      expect(ServiceBot::Actions::ButtonsHelper).to receive(:new).with(params: { ticket: ticket }).and_return(helper_double)
      expect(helper_double).to receive(:construct_buttons_list).with(
        [:conversation_reply, :update_properties, :ticket_approval_status]
      )

      notifier.send(:buttons)
    end
  end
end
