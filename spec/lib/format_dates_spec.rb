# frozen_string_literal: true

require 'spec_helper'

RSpec.describe FormatDates, type: :unit do
  let(:dummy) { Object.new.extend(FormatDates) }

  describe '#combine_date_time_params_for_formula' do
    it 'is a no-op when attributes is empty (support portal may pass {} when only formula fields exist)' do
      attributes = {}
      dummy.send(:combine_date_time_params_for_formula, attributes)
      expect(attributes).to eq({})
    end

    it 'merges _date / _time pairs into the base key and leaves other attributes' do
      attributes = {
        'field_date' => '2026-02-06',
        'field_time' => '14:30',
        'other_field' => 'value'
      }

      dummy.send(:combine_date_time_params_for_formula, attributes)

      expect(attributes['field']).to be_present
      expect(attributes['field_date']).to be_nil
      expect(attributes['field_time']).to be_nil
      expect(attributes['other_field']).to eq('value')
    end

    it 'merges when only _date is present (no _time)' do
      attributes = {
        'field_date' => '2026-02-06',
        'other_field' => 'value'
      }

      dummy.send(:combine_date_time_params_for_formula, attributes)

      expect(attributes['field']).to be_present
      expect(attributes['field_date']).to be_nil
      expect(attributes['other_field']).to eq('value')
    end

    it 'does not merge a lone _time without a matching _date key' do
      attributes = {
        'field_time' => '14:30',
        'other_field' => 'value'
      }

      dummy.send(:combine_date_time_params_for_formula, attributes)

      expect(attributes['field']).to be_nil
      expect(attributes['field_time']).to eq('14:30')
      expect(attributes['other_field']).to eq('value')
    end

    it 'removes blank _date/_time keys without setting the base key when both are blank' do
      attributes = {
        'field_date' => '',
        'field_time' => '',
        'other_field' => 'value'
      }

      dummy.send(:combine_date_time_params_for_formula, attributes)

      expect(attributes['field_date']).to be_nil
      expect(attributes['field_time']).to be_nil
      expect(attributes['field']).to be_nil
      expect(attributes['other_field']).to eq('value')
    end

    it 'handles multiple _date / _time pairs in one attributes hash' do
      attributes = {
        'field1_date' => '2026-02-06',
        'field1_time' => '14:30',
        'field2_date' => '2026-02-07',
        'field2_time' => '10:00',
        'other_field' => 'value'
      }

      dummy.send(:combine_date_time_params_for_formula, attributes)

      expect(attributes['field1']).to be_present
      expect(attributes['field2']).to be_present
      expect(attributes['field1_date']).to be_nil
      expect(attributes['field1_time']).to be_nil
      expect(attributes['field2_date']).to be_nil
      expect(attributes['field2_time']).to be_nil
      expect(attributes['other_field']).to eq('value')
    end
  end
end
