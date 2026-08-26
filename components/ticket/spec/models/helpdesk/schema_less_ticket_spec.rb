# frozen_string_literal: true
require "#{Ticket::Engine.root}/spec/spec_helper.rb"

describe Helpdesk::SchemaLessTicket do
  include PushToCentralHelper
  describe '#unset_detected_language' do
    let(:schema_less_ticket) { described_class.new }
    def enable_freddy_translations
      allow(schema_less_ticket).to receive_message_chain(:account, :freddy_translations_enabled?).and_return(true)
    end
    def disable_freddy_translations
      allow(schema_less_ticket).to receive_message_chain(:account, :freddy_translations_enabled?).and_return(false)
    end
    def ticket
      allow(schema_less_ticket).to receive(:ticket).and_return(double('Ticket', update_summary_lang: true))
    end
    context 'when freddy_translations is not enabled' do
      it 'returns nil' do
        disable_freddy_translations
        expect(schema_less_ticket.send(:unset_detected_language)).to eq(nil)
      end
    end
    context 'when freddy_translations is enabled' do
      context 'when summary is not present' do
        it 'returns nil' do
          enable_freddy_translations
          allow(schema_less_ticket).to receive(:summary).and_return(nil)
          expect(schema_less_ticket.send(:unset_detected_language)).to eq(false)
        end
      end
      context 'when summary is present and summary is changed' do
        it 'sets the detected language as nil' do
          enable_freddy_translations
          allow(schema_less_ticket).to receive(:summary).and_return('Ticket Summary')
          allow(schema_less_ticket).to receive(:saved_change_to_text_tc03?).and_return(true)
          allow(schema_less_ticket).to receive(:ticket).and_return(ticket)
          allow(ticket).to receive(:update_summary_lang).with(nil)
          expect(schema_less_ticket.send(:unset_detected_language)).to eq(true)
        end
      end
    end
  end

  describe 'detected_languages_change via text_tc04' do
    it 'reads and writes nested hash through text_tc04' do
      rec = described_class.new
      rec.text_tc04 = {}
      payload = { ticket: { current_lang: 'en', previous_lang: nil } }
      rec.detected_languages_change = payload
      expect(rec.detected_languages_change).to eq(payload)
      expect(rec.text_tc04[:detected_languages_change]).to eq(payload)
    end
  end

  describe 'reply_translation_disabled_user_ids via text_tc04' do
    it 'reads ids from symbol or string key in text_tc04' do
      rec = described_class.new
      rec.text_tc04 = { reply_translation_disabled_user_ids: [1, 2] }
      expect(rec.reply_translation_disabled_user_ids).to eq([1, 2])

      rec.text_tc04 = { 'reply_translation_disabled_user_ids' => [3, 4] }
      expect(rec.reply_translation_disabled_user_ids).to eq([3, 4])
    end

    it 'returns empty array when text_tc04 is blank or keys are absent' do
      rec = described_class.new
      rec.text_tc04 = nil
      expect(rec.reply_translation_disabled_user_ids).to eq([])

      rec.text_tc04 = {}
      expect(rec.reply_translation_disabled_user_ids).to eq([])
    end

    it 'assigns via writer and persists under text_tc04' do
      rec = described_class.new
      rec.text_tc04 = { other: 1 }
      rec.reply_translation_disabled_user_ids = [9, 10]
      expect(rec.text_tc04[:reply_translation_disabled_user_ids]).to eq([9, 10])
      expect(rec.text_tc04[:other]).to eq(1)
    end
  end

  context 'when unindexed ticket fields are updated' do
    it 'does not enqueue the search and central payload' do
      ticket = Account.current.tickets.first
      schema_less_ticket = ticket.schema_less_ticket
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        schema_less_ticket.sender_email = 'test@yopmail.com'
        schema_less_ticket.save
        expect(schema_less_ticket.send(:update_es_index)).to eq(nil)
        expect(SearchV2::SearchPoller.jobs.count).to eq(FreshPipe.jobs.count)
      end
    end
  end

  context 'when indexed ticket fields are updated' do
    it 'enqueues the search and central payload' do
      ticket = Account.current.tickets.first
      schema_less_ticket = ticket.schema_less_ticket
      Sidekiq::Worker.clear_all
      Sidekiq::Testing.fake! do
        schema_less_ticket.to_emails = ['test@yopmail.com']
        schema_less_ticket.save
        ticket_update_search_payload_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('ticket_update') }[0]['args'][0]['uuid']
        ticket_update_central_payload = central_v2_payload('ticket_update')[:payload]
        expect(ticket_update_central_payload[:uuid]).to eq(ticket_update_search_payload_uuid)
      end
    end
  end

  context 'When assignment policy is changed' do
    it 'should update the assignment policy id' do
      ticket = Account.current.tickets.first
      schema_less_ticket = ticket.schema_less_ticket
      schema_less_ticket.assignment_policy_id = 1
      schema_less_ticket.save
      expect(schema_less_ticket.assignment_policy_id).to eq(1)
    end
  end

  context 'When IRP suggestion is applied' do
    it 'should update the irp_agent_suggestion_applied' do
      ticket = Account.current.tickets.first
      schema_less_ticket = ticket.schema_less_ticket
      schema_less_ticket.irp_agent_suggestion_applied = true
      schema_less_ticket.save
      expect(schema_less_ticket.irp_agent_suggestion_applied?).to eq(true)
    end
  end
end
