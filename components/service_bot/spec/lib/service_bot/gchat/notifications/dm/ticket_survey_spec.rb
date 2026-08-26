# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::Dm::TicketSurvey, type: :unit do
  include TicketHelper

  before do
    @account.main_portal_from_cache.make_current
    @requester = add_new_user(@account, { active: true })
    @requester.make_current
    allow_any_instance_of(Account).to receive_messages(va_summarize_enabled?: false)
  end

  let(:ticket) { create_ticket(requester_id: @requester.id) }

  let(:survey_options) do
    {
      survey_id: '8505da88-a4fd-47c4-8033-f4219ecf47fe',
      survey_link: 'https://localhost.freshgenie.com/survey/fill_survey/c/YlhT44',
      survey_message: 'Please rate your experience.',
      survey_button_text: 'Take the survey',
      user_id: @requester.id,
      user_email: @requester.email
    }
  end

  let(:params) { { object_id: ticket.id, options: survey_options } }
  let(:ticket_survey) { described_class.new(params: params) }

  describe '#initialize' do
    it 'stores the params' do
      expect(ticket_survey.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#call' do
    it 'sends survey payload with GCHAT cards and button' do
      captured = nil
      allow(ServiceBot::Actions::PostMessage).to receive(:new) do |args|
        captured = args[:payload]
        double(call: true)
      end

      ticket_survey.call

      gchat = captured.dig(:body, 'GCHAT')
      expect(gchat['cards'].first['cardId']).to eq('ticketSurvey')
      expect(gchat['cards'].first.dig('card', 'sections', 1, 'widgets', 0, 'buttonList', 'buttons', 0, 'onClick', 'openLink', 'url'))
        .to include('fill_survey')
    end

    it 'returns the result of PostMessage#call' do
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double(call: :sent))
      expect(ticket_survey.call).to eq(:sent)
    end
  end

  describe '#survey_payload (private)' do
    it 'uses :gchat_ticket_survey template with options as template_params' do
      factory_double = double(dm_payload: { body: {} })
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        hash_including(
          template: :gchat_ticket_survey,
          template_params: survey_options
        )
      ).and_return(factory_double)

      ticket_survey.send(:survey_payload)
    end
  end

  describe '#survey_context (private)' do
    context 'when dm_thread_support? is false' do
      before { allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false) }

      it 'returns only channel_context without thread info' do
        ctx = ticket_survey.send(:survey_context)
        expect(ctx[:user_email]).to eq(@requester.email)
        expect(ctx[:channel_type]).to eq('GCHAT')
        expect(ctx).not_to have_key(:dm_thread_id)
        expect(ctx).not_to have_key(:reference_id)
      end
    end

    context 'when dm_thread_support? is true' do
      before { allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true) }

      it 'merges dm_thread_id and ticket_reference_id into context' do
        ctx = ticket_survey.send(:survey_context)
        expect(ctx[:user_email]).to eq(@requester.email)
        expect(ctx[:channel_type]).to eq('GCHAT')
        expect(ctx).to have_key(:dm_thread_id)
        expect(ctx).to have_key(:reference_id)
      end

      it 'includes the thread_id when a gchat thread exists' do
        ServicebotThread.create!(
          user_id: @requester.id,
          threadable: ticket,
          channel: 'gchat',
          thread_id: 'survey-thread-1',
          scope: 'dm_scope'
        )
        ctx = ticket_survey.send(:survey_context)
        expect(ctx[:dm_thread_id]).to eq('survey-thread-1')
        expect(ctx[:reference_id]).to be_nil
      end

      it 'includes reference_id when no gchat thread exists' do
        ctx = ticket_survey.send(:survey_context)
        expect(ctx[:dm_thread_id]).to be_nil
        expect(ctx[:reference_id]).to be_present
      end
    end
  end

  describe '#ticket (private)' do
    it 'finds the ticket by object_id' do
      expect(ticket_survey.send(:ticket)).to eq(ticket)
    end

    it 'returns nil for non-existent object_id' do
      notifier = described_class.new(params: { object_id: -1, options: survey_options })
      expect(notifier.send(:ticket)).to be_nil
    end

    it 'is memoized' do
      first = ticket_survey.send(:ticket)
      second = ticket_survey.send(:ticket)
      expect(first).to equal(second)
    end
  end

  describe '#channel_context (private)' do
    it 'returns user_email and GCHAT channel_type' do
      ctx = ticket_survey.send(:channel_context)
      expect(ctx).to eq(user_email: @requester.email, channel_type: 'GCHAT')
    end
  end

  describe '#send_survey_notification (private)' do
    it 'posts the DM payload built for the survey' do
      post_double = instance_double(ServiceBot::Actions::PostMessage, call: :posted)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_double)

      ticket_survey.send(:send_survey_notification)

      expect(ServiceBot::Actions::PostMessage).to have_received(:new).with(payload: ticket_survey.send(:survey_payload))
      expect(post_double).to have_received(:call)
    end
  end
end
