# frozen_string_literal: true
require "#{Ticket::Engine.root}/spec/spec_helper.rb"

describe Helpdesk::NoteBody do
  describe '#unset_detected_language' do
    let(:note_body) { described_class.new }
    def enable_freddy_translations
      allow(note_body).to receive_message_chain(:account, :freddy_translations_enabled?).and_return(true)
    end
    def disable_freddy_translations
      allow(note_body).to receive_message_chain(:account, :freddy_translations_enabled?).and_return(false)
    end
    def note
      instance_double(Helpdesk::Note, notable_type: 'Helpdesk::Ticket', detected_lang: 'en', update_detected_lang: true)
    end
    def invalid_note
      instance_double(Helpdesk::Note, notable_type: 'Itil::Problem')
    end
    context 'when freddy_translations is not enabled' do
      it 'returns nil' do
        disable_freddy_translations
        expect(note_body.send(:unset_detected_language)).to eq(nil)
      end
    end
    context 'when freddy_translations is enabled' do
      context 'when notable_type is not ticket' do
        it 'returns false' do
          enable_freddy_translations
          allow(note_body).to receive(:note).and_return(invalid_note)
          expect(invalid_note).not_to receive(:update_detected_lang)
          expect(note_body.send(:unset_detected_language)).to eq(false)
        end
      end
      context 'when notable_type is ticket' do
        it 'set the detected language as nil' do
          enable_freddy_translations
          allow(note_body).to receive(:saved_change_to_body?).and_return(true)
          allow(note_body).to receive(:note).and_return(note)
          allow(note).to receive(:update_detected_lang).with(nil)
          expect(note_body.send(:unset_detected_language)).to eq(true)
        end
      end
    end
  end

  describe '#force_index' do
    it 'should force index for note_bodies' do
      index_name = 'index_note_bodies_on_account_id_and_note_id'
      note_bodies_count = Account.current.reload.note_bodies.count
      expect(Account.current.reload.note_bodies.force_index(index_name).count).to eq(note_bodies_count)
    end
  end
end
