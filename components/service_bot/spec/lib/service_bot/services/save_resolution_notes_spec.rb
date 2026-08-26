# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Services::SaveResolutionNotes, type: :unit do
  include TicketHelper

  let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id, ticket_lang: 'en') }
  let(:resolution_notes_key) do
    Ticket::FreddyTicketConstants::REDIS_KEYS[:ticket_resolution_notes] % {
      account_id: Account.current.id,
      ticket_display_id: ticket.display_id
    }
  end

  before do
    @agent.make_current
    allow_any_instance_of(Account).to receive(:system_user_from_cache).and_return(double('User', id: 999))
  end

  describe '#call' do
    context 'when resolution notes feature is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(false)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      end

      it 'does not save resolution notes' do
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => { generated_text: 'Notes' }.to_json })

        expect(ticket).not_to receive(:update_ticket_attributes)
        described_class.new(ticket).call
      end
    end

    context 'when freddy copilot addon is disabled' do
      before do
        allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
      end

      it 'does not save resolution notes' do
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => { generated_text: 'Notes' }.to_json })

        expect(ticket).not_to receive(:update_ticket_attributes)
        described_class.new(ticket).call
      end
    end

    context 'when resolution notes feature is enabled' do
      before do
        allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
      end

      it 'saves resolution notes with correct attributes' do
        resolution_data = { generated_text: '<p>Resolution notes</p>' }.to_json
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => resolution_data })
        allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')
        allow(Helpdesk::HtmlSanitizer).to receive(:plain).with('<p>Resolution notes</p>').and_return('Resolution notes')

        expect(ticket).to receive(:update_ticket_attributes).with(
          resolution_notes_attributes: hash_including(
            notes: 'Resolution notes',
            notes_html: '<p>Resolution notes</p>',
            user_id: 999
          )
        )

        described_class.new(ticket).call
      end

      it 'does not save when cached_data is blank' do
        allow(BaseRedis).to receive(:get_full_hash).and_return({})

        expect(ticket).not_to receive(:update_ticket_attributes)
        described_class.new(ticket).call
      end

      it 'does not save when resolution_data_json is blank for target language' do
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'other_lang' => 'data' })
        allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')

        expect(ticket).not_to receive(:update_ticket_attributes)
        described_class.new(ticket).call
      end

      it 'does not save when generated_text is not present in JSON' do
        resolution_data = { some_other_field: 'value' }.to_json
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => resolution_data })
        allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')

        expect(ticket).not_to receive(:update_ticket_attributes)
        described_class.new(ticket).call
      end

      it 'handles JSON parse error gracefully' do
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => 'invalid json' })
        allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')
        allow(Rails.logger).to receive(:error)

        expect(Rails.logger).to receive(:error).with(/Failed to parse resolution notes from Redis/)
        expect(ticket).not_to receive(:update_ticket_attributes)
        described_class.new(ticket).call
      end

      it 'handles save error gracefully' do
        resolution_data = { generated_text: '<p>Resolution notes</p>' }.to_json
        allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => resolution_data })
        allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')
        allow(Helpdesk::HtmlSanitizer).to receive(:plain).with('<p>Resolution notes</p>').and_return('Resolution notes')
        allow(ticket).to receive(:update_ticket_attributes).and_raise(StandardError.new('Save failed'))
        allow(Rails.logger).to receive(:error)

        expect(Rails.logger).to receive(:error).with(/Failed to save resolution notes/)
        expect { described_class.new(ticket).call }.not_to raise_error
      end

      context 'language fallback chain' do
        it 'uses ticket_lang when present' do
          resolution_data = { generated_text: '<p>Resolution notes</p>' }.to_json
          allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => resolution_data })
          allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')
          allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Resolution notes')

          expect(ticket).to receive(:update_ticket_attributes)
          described_class.new(ticket).call
        end

        it 'uses responder language when ticket_lang is nil' do
          allow(ticket).to receive(:ticket_lang).and_return(nil)
          allow(ticket).to receive(:responder).and_return(double('Responder', language: 'fr'))
          resolution_data = { generated_text: '<p>Notes de résolution</p>' }.to_json
          allow(BaseRedis).to receive(:get_full_hash).and_return({ 'fr' => resolution_data })
          allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('fr').and_return('fr')
          allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Notes de résolution')

          expect(ticket).to receive(:update_ticket_attributes).with(
            resolution_notes_attributes: hash_including(notes: 'Notes de résolution')
          )

          described_class.new(ticket).call
        end

        it 'uses account language when ticket_lang and responder language are nil' do
          allow(ticket).to receive(:ticket_lang).and_return(nil)
          allow(ticket).to receive(:responder).and_return(double('Responder', language: nil))
          allow_any_instance_of(Account).to receive(:language).and_return('es')
          resolution_data = { generated_text: '<p>Notas de resolución</p>' }.to_json
          allow(BaseRedis).to receive(:get_full_hash).and_return({ 'es' => resolution_data })
          allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('es').and_return('es')
          allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Notas de resolución')

          expect(ticket).to receive(:update_ticket_attributes).with(
            resolution_notes_attributes: hash_including(notes: 'Notas de resolución')
          )

          described_class.new(ticket).call
        end

        it 'uses I18n.default_locale when all language sources are nil' do
          allow(ticket).to receive(:ticket_lang).and_return(nil)
          allow(ticket).to receive(:responder).and_return(nil)
          allow_any_instance_of(Account).to receive(:language).and_return(nil)
          allow(I18n).to receive(:default_locale).and_return(:en)
          resolution_data = { generated_text: '<p>Resolution notes</p>' }.to_json
          allow(BaseRedis).to receive(:get_full_hash).and_return({ 'en' => resolution_data })
          allow(Ticket::FreddyTicketConstants).to receive(:target_language).with('en').and_return('en')
          allow(Helpdesk::HtmlSanitizer).to receive(:plain).and_return('Resolution notes')

          expect(ticket).to receive(:update_ticket_attributes).with(
            resolution_notes_attributes: hash_including(notes: 'Resolution notes')
          )

          described_class.new(ticket).call
        end
      end
    end

    context 'when ticket is nil' do
      it 'handles nil ticket gracefully' do
        allow(Rails.logger).to receive(:error)
        allow_any_instance_of(Account).to receive(:ticket_resolution_notes_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)

        expect { described_class.new(nil).call }.not_to raise_error
      end
    end
  end
end
