# frozen_string_literal: true
require "#{Ticket::Engine.root}/spec/spec_helper.rb"

describe Helpdesk::SchemaLessNote do
  describe '#detected_lang' do
    let(:schema_less_note) { described_class.new }
    it 'returns detected_lang' do
      allow(schema_less_note).to receive(:additional_data).and_return({detected_lang: 'en'})
      expect(schema_less_note.detected_lang).to eq('en')
    end
  end
  describe '#detected_lang=' do
    let(:schema_less_note) { described_class.new }
    it 'returns detected_lang' do
      additional_data_double = double('additional_data', :[]= => true)
      allow(schema_less_note).to receive(:additional_data).and_return(additional_data_double)
      schema_less_note.detected_lang = 'en'
      expect(additional_data_double).to have_received(:[]=).with(:detected_lang, 'en')
    end
  end

  describe '.agent_resp_time_by_bhrs_column' do
    it 'returns int_nc04' do
      expect(described_class.agent_resp_time_by_bhrs_column).to eq(:int_nc04)
    end
  end
end
