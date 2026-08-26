# frozen_string_literal: true

# Split from ticket_spec.rb for slow-spec CI. Uses doubles only — no ticket_spec heavy `before` setup.

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  context 'Freddy Powered Translations' do
    let(:ticket) { described_class.new }

    context 'language updates persistence' do
      describe '#update_ticket_lang' do
        it 'updates ticket_lang in detected_languages' do
          schema_less = instance_double('Helpdesk::SchemaLessTicket', save: true)
          allow(ticket).to receive(:schema_less_ticket).and_return(schema_less)
          allow(schema_less).to receive(:detected_languages).and_return({})
          allow(schema_less).to receive(:detected_languages=)
          expect(ticket.update_ticket_lang('en')).to eq(true)
          expect(schema_less).to have_received(:detected_languages=).with(
            satisfy { |h| h.is_a?(Hash) && (h[:ticket] == 'en' || h['ticket'] == 'en') }
          )
        end
      end

      describe '#update_summary_lang' do
        it 'updates summary_lang in detected_languages' do
          schema_less = instance_double('Helpdesk::SchemaLessTicket', save: true)
          allow(ticket).to receive(:schema_less_ticket).and_return(schema_less)
          allow(schema_less).to receive(:detected_languages).and_return({})
          allow(schema_less).to receive(:detected_languages=)
          expect(ticket.update_summary_lang('en')).to eq(true)
          expect(schema_less).to have_received(:detected_languages=).with(
            satisfy { |h| h.is_a?(Hash) && (h[:summary] == 'en' || h['summary'] == 'en') }
          )
        end
      end

      describe '#update_resolution_lang' do
        it 'updates resolution_lang in detected_languages' do
          t = described_class.new
          schema_less = instance_double('Helpdesk::SchemaLessTicket', save: true)
          allow(t).to receive(:schema_less_ticket).and_return(schema_less)
          allow(schema_less).to receive(:detected_languages).and_return({})
          allow(schema_less).to receive(:detected_languages=)
          expect(t.update_resolution_lang('en')).to eq(true)
          expect(schema_less).to have_received(:detected_languages=).with(
            satisfy { |h| h.is_a?(Hash) && (h[:resolution] == 'en' || h['resolution'] == 'en') }
          )
        end
      end
    end

    describe '#ticket_lang_change' do
      let(:acct) { instance_double(Account) }

      before do
        allow(ticket).to receive(:account).and_return(acct)
        allow(ticket).to receive(:schema_less_ticket).and_return(schema_less_stub)
      end

      let(:schema_less_stub) { instance_double('Helpdesk::SchemaLessTicket') }

      it 'returns nil when ai_copilot_translation_ux_improvements is disabled' do
        allow(acct).to receive(:ai_copilot_translation_ux_improvements?).and_return(false)
        expect(ticket.ticket_lang_change).to be_nil
      end

      it 'returns nil when detected_languages_change is not present' do
        allow(acct).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow(schema_less_stub).to receive(:detected_languages_change).and_return(nil)
        expect(ticket.ticket_lang_change).to be_nil
      end

      it 'returns current_lang from ticket entry with symbol keys' do
        allow(acct).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow(schema_less_stub).to receive(:detected_languages_change).and_return({ ticket: { current_lang: 'fr' } })
        expect(ticket.ticket_lang_change).to eq('fr')
      end

      it 'returns current_lang from ticket entry with string keys' do
        allow(acct).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow(schema_less_stub).to receive(:detected_languages_change).and_return({ 'ticket' => { 'current_lang' => 'es' } })
        expect(ticket.ticket_lang_change).to eq('es')
      end

      it 'returns nil when change is not a Hash' do
        allow(acct).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow(schema_less_stub).to receive(:detected_languages_change).and_return('not_a_hash')
        expect(ticket.ticket_lang_change).to be_nil
      end

      it 'returns nil when hash has no ticket entry' do
        allow(acct).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow(schema_less_stub).to receive(:detected_languages_change).and_return({ other: {} })
        expect(ticket.ticket_lang_change).to be_nil
      end
    end

    describe '#unset_detected_language' do
      def enable_freddy_translations
        allow(ticket).to receive_message_chain(:account, :freddy_translations_enabled?).and_return(true)
      end

      def disable_freddy_translations
        allow(ticket).to receive_message_chain(:account, :freddy_translations_enabled?).and_return(false)
      end

      context 'when freddy_translations is not enabled' do
        it 'returns nil' do
          disable_freddy_translations
          expect(ticket.send(:unset_detected_language)).to eq(nil)
        end
      end

      context 'when freddy_translations is enabled' do
        context 'when description or subject is not modified' do
          it 'returns nil' do
            enable_freddy_translations
            allow(ticket).to receive(:subject_or_description_changed?).and_return(false)
            expect(ticket.send(:unset_detected_language)).to eq(nil)
          end
        end

        context 'when summary is present and summary is changed' do
          it 'sets the detected language as nil' do
            enable_freddy_translations
            allow(ticket).to receive(:subject_or_description_changed?).and_return(true)
            allow(ticket).to receive(:update_ticket_lang).with(nil).and_return(true)
            expect(ticket.send(:unset_detected_language)).to eq(true)
          end
        end
      end
    end
  end
end
