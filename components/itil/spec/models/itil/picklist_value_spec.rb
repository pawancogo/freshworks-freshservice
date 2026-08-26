# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::PicklistValue do
  include Itil::AdminHelper

  describe '#translated_value' do
    context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is false' do
      let(:picklist_field) { Itil::PicklistValue.new(value: '&amp; Custom Field', pickable_type: 'Itil::CustomFormField') }
      it 'nested_default_field returns escaped label' do
        expect(picklist_field.translated_value).to eq('&amp; Custom Field')
      end
    end

    context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is true' do
      let(:picklist_field) { Itil::PicklistValue.new(value: '&amp; Custom Field', pickable_type: 'Itil::CustomFormField') }
      it 'nested_default_field returns unescaped label' do
        expect(picklist_field.translated_value(true)).to eq('& Custom Field')
      end
    end

    context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is false' do
      let(:picklist_field) { Itil::PicklistValue.new(value: '&amp; Custom Field', pickable_type: 'Itil::CustomFormField') }
      it 'nested_default_field returns escaped label' do
        expect(picklist_field.translated_value).to eq('&amp; Custom Field')
      end
    end

    context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is true' do
      let(:picklist_field) { Itil::PicklistValue.new(value: '&amp; Custom Field', pickable_type: 'Itil::CustomFormField') }
      it 'nested_default_field returns unescaped label' do
        expect(picklist_field.translated_value(true)).to eq('& Custom Field')
      end
    end

    context 'api name case - with pickable as Itil::CustomFormField' do
      it 'should return the format of api name for itil picklist choice' do
        change_field = create_custom_field('change', {field_type: 'custom_dropdown'})
        picklist_value = change_field.picklist_values.reload.first
        expect(picklist_value.safe_send(:format_api_name)).to_not(be_nil)
        allow_any_instance_of(Itil::PicklistValue).to(receive(:pickable).and_return(nil))
        expect(picklist_value.safe_send(:format_api_name)).to_not(be_nil)
      end
    end
  end

  describe 'id_generator_options redis_key_proc' do
    let(:redis_key_proc) { Itil::PicklistValue.id_generator_redis_key_proc }
    let(:expected_key_type) { :"#{Itil::PicklistValue.name.parameterize.underscore}_display_id" }

    it 'passes Account.current.id when new_choice_display_id_logic? is false' do
      allow(Account.current).to receive(:new_choice_display_id_logic?).and_return(false)
      allow(Account.current).to receive(:id).and_return(101)
      captured = []
      allow(Redis::RedisKeys).to receive(:key) do |key_type, value|
        captured << [key_type, value]
        "PREFIX:#{value}"
      end
      expect(redis_key_proc.call).to eq('PREFIX:101')
      expect(captured).to eq([[expected_key_type, 101]])
    end

    it 'passes Account.current.id when new_choice_display_id_logic? is true and account is not sandbox' do
      allow(Account.current).to receive(:new_choice_display_id_logic?).and_return(true)
      allow(Account.current).to receive(:is_sandbox?).and_return(false)
      allow(Account.current).to receive(:id).and_return(202)
      captured = []
      allow(Redis::RedisKeys).to receive(:key) do |key_type, value|
        captured << [key_type, value]
        "PREFIX:#{value}"
      end
      expect(redis_key_proc.call).to eq('PREFIX:202')
      expect(captured).to eq([[expected_key_type, 202]])
    end

    it 'passes Account.current.prod_account_id when new_choice_display_id_logic? is true and account is sandbox' do
      allow(Account.current).to receive(:new_choice_display_id_logic?).and_return(true)
      allow(Account.current).to receive(:is_sandbox?).and_return(true)
      allow(Account.current).to receive(:prod_account_id).and_return(303)
      captured = []
      allow(Redis::RedisKeys).to receive(:key) do |key_type, value|
        captured << [key_type, value]
        "PREFIX:#{value}"
      end
      expect(redis_key_proc.call).to eq('PREFIX:303')
      expect(captured).to eq([[expected_key_type, 303]])
    end
  end
end
