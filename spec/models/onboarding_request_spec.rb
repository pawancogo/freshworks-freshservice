# frozen_string_literal: true
require 'spec_helper'

RSpec.describe 'OnboardingRequest' do
  describe 'OnboardingRequest Methods Unit Tests' do
    include Itil::AdminHelper
    include WorkspaceHelper

    let(:test_instance) { OnboardingRequest.new }
    let(:custom_date_type) { CustomFields::Constants::CUSTOM_FIELD_PROPS[:custom_date][:type] }
    let(:actor_id) { 123 }
    let(:filled_actor_data) do
      double('FilledActorData',
             field_info: [],
             field_data: [
               {
                 'options_meta' => [
                   { 'name' => 'start_date', 'type' => custom_date_type, 'value' => '2024-11-21' },
                   { 'name' => 'end_date', 'type' => 'other_type', 'value' => nil },
                   { 'name' => 'valid_field', 'type' => custom_date_type, 'value' => '2024-11-21' },
                   { 'name' => 'valid_field_2', 'type' => 501, 'value' => '501' },
                 ]
               },
             { 'options_meta' => nil },
             { 'options_meta' => [] }
      ]
      )
    end

    before do
      allow(test_instance).to receive(:filled_actor_data).with(actor_id).and_return(filled_actor_data)
      allow(test_instance).to receive(:convert_date_to_iso).and_return('2024-11-21T00:00:00Z')
      allow(CustomFields::Constants).to receive(:CUSTOM_FIELD_PROPS).and_return({ custom_date: { type: 'custom_date_type' } })
    end

    it 'processes options_meta to extract and convert custom_date fields to ISO format' do
      result = test_instance.placeholders_hash(actor_id)
      expect(result).to include('start_date_iso' => '2024-11-21T00:00:00Z')
    end

    it 'does not process fields with options_meta as null' do
      result = test_instance.placeholders_hash(actor_id)
      expect(result).not_to include('other_field_iso')
    end
  end
end
