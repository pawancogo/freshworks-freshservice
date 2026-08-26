# frozen_string_literal: true

# Provide minimal Base presenter constant to satisfy inheritance at require-time
module Shared
  module Services
    module ConditionFilters
      module Presenters
        class Base; end
      end
    end
  end
end

require "#{ROOT}/lib/users/services/condition_filters/presenters/fields"

RSpec.describe Users::Services::ConditionFilters::Presenters::Fields, type: :unit do
  let(:field) { double('Field') }
  subject(:presenter) { described_class.allocate.tap { |p| p.instance_variable_set(:@field, field) } }

  before do
    allow(presenter).to receive(:field).and_return(field)
  end

  describe '#field_choices' do
    it 'returns available timezones when field_type is default_time_zone' do
      allow(presenter).to receive(:field_type).and_return('default_time_zone')
      va_constants = Module.new
      va_constants.const_set(:AVAILABLE_TIMEZONES, { 'IST' => 'Asia/Kolkata', 'UTC' => 'UTC' })
      stub_const('Va::Constants', va_constants)
      expect(presenter.field_choices).to eq({ 'IST' => 'Asia/Kolkata', 'UTC' => 'UTC' })
    end

    it 'returns available locales when field_type is default_language' do
      allow(presenter).to receive(:field_type).and_return('default_language')
      va_constants = Module.new
      va_constants.const_set(:AVAILABLE_LOCALES, { 'en' => 'English', 'fr' => 'Français' })
      stub_const('Va::Constants', va_constants)
      expect(presenter.field_choices).to eq({ 'en' => 'English', 'fr' => 'Français' })
    end

    it 'returns locations from Locations public interface when field_type is default_location_id' do
      allow(presenter).to receive(:field_type).and_return('default_location_id')
      instance = instance_double('Locations::Services::PublicInterface', locations_name_by_id: { 1 => 'HQ', 2 => 'Branch' })
      klass = class_double('Locations::Services::PublicInterface').as_stubbed_const
      allow(klass).to receive(:new).and_return(instance)
      expect(presenter.field_choices).to eq({ 1 => 'HQ', 2 => 'Branch' })
    end

    it 'maps time format choices when field_type is default_time_format' do
      allow(presenter).to receive(:field_type).and_return('default_time_format')
      allow(field).to receive(:choices).and_return([
        { value: '12h', name: '12-hour' },
        { value: '24h', name: '24-hour' }
      ])
      expect(presenter.field_choices).to eq({ '12h' => '12-hour', '24h' => '24-hour' })
    end

    it 'maps custom dropdown choices when field_type is custom_dropdown' do
      allow(presenter).to receive(:field_type).and_return('custom_dropdown')
      allow(field).to receive(:choices).and_return([
        { name: 'A', value: 'a' },
        { name: 'B', value: 'b' }
      ])
      expect(presenter.field_choices).to eq({ 'A' => 'a', 'B' => 'b' })
    end

    it 'returns empty hash for other field_types' do
      allow(presenter).to receive(:field_type).and_return('text')
      expect(presenter.field_choices).to eq({})
    end
  end
end
