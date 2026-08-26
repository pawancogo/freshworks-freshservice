# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketSummary do
  include(::Ticket::TicketsTestHelper)

  describe 'Ticket Summary' do

    it 'should add base content after truncation to 24000 bytes - subject and description' do
      # Faker::Lorem.sentence(word_count: 8000) returns a sentence with over 50k bytesize
      ticket = create_ticket(subject: Faker::Lorem.sentence, description: Faker::Lorem.sentence(word_count: 8000))
      req_body = described_class.new(ticket: ticket).send(:fetch_req_body)
      expect("#{req_body[:subject]}#{req_body[:description]}".bytesize).to eq(24000)
    end

    it 'should add base content after truncation to 24000 bytes - previous summary' do
      ticket = create_ticket
      # Faker::Lorem.sentence(word_count: 8000) returns a sentence with over 50k bytesize
      ticket.update_ticket_attributes(summary: Faker::Lorem.sentence(word_count: 8000))
      req_body = described_class.new(ticket: ticket).send(:fetch_req_body)
      expect(req_body[:prev_summary].bytesize).to eq(24000)
    end

    it 'shouldnt truncate if subject and descripton are below 24000 bytes limit' do
      subject = Faker::Lorem.sentence
      description = Faker::Lorem.sentence(word_count: 100)
      ticket = create_ticket(subject: subject, description: description)
      req_body = described_class.new(ticket: ticket).send(:fetch_req_body)
      expect("#{req_body[:subject]}#{req_body[:description]}".bytesize).to eq("#{subject}#{description}".bytesize)
    end

    it 'shouldnt truncate if previous summary is below 24000 bytes limit' do
      summary = Faker::Lorem.sentence(word_count: 200)
      ticket = create_ticket
      ticket.update_ticket_attributes(summary: summary)
      req_body = described_class.new(ticket: ticket).send(:fetch_req_body)
      expect(req_body[:prev_summary].bytesize).to eq(summary.size)
    end

    it 'should return summary request body' do
      @agent.make_current
      subject = Faker::Lorem.sentence
      description = Faker::Lorem.sentence(word_count: 100)
      ticket = create_ticket(subject: subject, description: description)
      options = { feature_name: :ticket_summary, summary_type: :brief, target_language: 'en' }
      req_body = described_class.new(ticket: ticket, options: options).send(:summary_request_body)
      expect(req_body.keys).to contain_exactly(:conversations, :approval_info, :subject, :description, :ticket_id, :type, :target_lang, :context)
    end

    it 'should rescue and retry when sanitizer throws tree depth error' do
      @agent.make_current
      description = Faker::Lorem.sentence(word_count: 100)
      subject = Faker::Lorem.sentence
      call_count = 0
      allow(Helpdesk::HtmlSanitizer).to receive(:plain) do
        if call_count == 0
          call_count += 1
          raise StandardError.new('Tree depth exceeded')
        else
          'Cleaned content'
        end
      end
      ticket = create_ticket(subject: subject, description: description)
      options = { feature_name: :ticket_summary, summary_type: :brief, target_language: 'en' }
      req_body = described_class.new(ticket: ticket, options: options).send(:summary_request_body)
      expect(req_body.keys).to contain_exactly(:conversations, :approval_info, :subject, :description, :ticket_id, :type, :target_lang, :context)
      expect(req_body[:description]).to eq('Cleaned content')
    end
  end

  describe 'metrics helpers' do
    let(:ticket) { create_ticket }

    describe '#metrics_context_type' do
      it 'returns ticket_summary when feature_name is ticket_summary' do
        options = { feature_name: :ticket_summary }
        summary = described_class.new(ticket: ticket, options: options)
        expect(summary.send(:metrics_context_type)).to eq('ticket_summary')
      end

      it 'returns ticket_resolution_notes when feature_name is ticket_resolution_notes' do
        options = { feature_name: :ticket_resolution_notes }
        summary = described_class.new(ticket: ticket, options: options)
        expect(summary.send(:metrics_context_type)).to eq('ticket_resolution_notes')
      end

      it 'returns ticket_summary when feature_name is nil' do
        options = {}
        summary = described_class.new(ticket: ticket, options: options)
        expect(summary.send(:metrics_context_type)).to eq('ticket_summary')
      end
    end

    describe '#metrics_event_type' do
      it 'returns ticket_summary_usage when feature_name is ticket_summary' do
        options = { feature_name: :ticket_summary }
        summary = described_class.new(ticket: ticket, options: options)
        expect(summary.send(:metrics_event_type)).to eq('ticket_summary_usage')
      end

      it 'returns resolution_notes_usage when feature_name is ticket_resolution_notes' do
        options = { feature_name: :ticket_resolution_notes }
        summary = described_class.new(ticket: ticket, options: options)
        expect(summary.send(:metrics_event_type)).to eq('resolution_notes_usage')
      end

      it 'returns ticket_summary_usage when feature_name is nil' do
        options = {}
        summary = described_class.new(ticket: ticket, options: options)
        expect(summary.send(:metrics_event_type)).to eq('ticket_summary_usage')
      end
    end
  end

  describe 'copilot analytics' do
    let(:ticket) { create_ticket }

    before do
      @agent.make_current
    end

    context 'when generating ticket summary' do
      it 'sends analytics with ticket_summary context_type' do
        options = { feature_name: :ticket_summary, summary_type: :brief }
        summary = described_class.new(ticket: ticket, options: options)

        expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
          params: hash_including(
            action: 'ticket_summary_usage',
            context_type: 'ticket_summary'
          )
        ).and_return(double(call: nil))

        summary.send(:send_copilot_analytics, action: 'ticket_summary_usage')
      end
    end

    context 'when generating resolution notes' do
      it 'sends analytics with ticket_resolution_notes context_type' do
        options = { feature_name: :ticket_resolution_notes, summary_type: :resolution }
        summary = described_class.new(ticket: ticket, options: options)

        expect(Freddy::CopilotReportsGenerate).to receive(:new).with(
          params: hash_including(
            action: 'resolution_notes_usage',
            context_type: 'ticket_resolution_notes'
          )
        ).and_return(double(call: nil))

        summary.send(:send_copilot_analytics, action: 'resolution_notes_usage')
      end
    end
  end
end
