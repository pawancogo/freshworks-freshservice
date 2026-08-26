# frozen_string_literal: true

require 'spec_helper'

# Named class so type checker can resolve #custom_validation_error_overridden_by_business_rules?
class BrCustomValidationExclusionTestController < ActionController::API
  include ApiBrRequestItemHelper
  include Ticket::BrCustomValidationExclusionConcern
end

RSpec.describe Ticket::BrCustomValidationExclusionConcern, type: :unit do
  let(:controller_instance) { BrCustomValidationExclusionTestController.new }

  describe 'VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT' do
    it 'equals hidden and disabled' do
      expect(Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT).to eq(%w[hidden disabled])
    end
  end

  describe '#custom_validation_error_overridden_by_business_rules?' do
    let(:item_id) { '1' }
    let(:custom_validation_error) do
      { error_key: :cf_quantity, error_value: :custom_validation, field_name: 'Quantity' }
    end

    it 'returns true when BR overrides the field (field in hidden exclusions)' do
      payload = { item_id => { 'hidden' => '["Quantity"]', 'disabled' => '[]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_validation_error, item_id)

      expect(result).to be true
    end

    it 'returns false when field is not in exclusions' do
      payload = { item_id => { 'hidden' => '["OtherField"]', 'disabled' => '[]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_validation_error, item_id)

      expect(result).to be false
    end

    it 'returns false when token is nil' do
      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, nil, custom_validation_error, item_id)

      expect(result).to be_falsey
    end

    it 'returns false when token is blank string' do
      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, '', custom_validation_error, item_id)

      expect(result).to be_falsey
    end

    it 'returns false when error_value is not custom_validation' do
      missing_field_error = { error_key: :cf_name, error_value: :missing_field, field_name: 'Name' }
      payload = { item_id => { 'hidden' => '["Name"]', 'disabled' => '[]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, missing_field_error, item_id)

      expect(result).to be false
    end

    it 'returns true for item 1, false for item 2 when only item 1 has field in exclusions' do
      custom_err_a = { error_key: :cf_a, error_value: :custom_validation, field_name: 'FieldA' }
      custom_err_b = { error_key: :cf_b, error_value: :custom_validation, field_name: 'FieldB' }
      payload = {
        '1' => { 'hidden' => '["FieldA"]', 'disabled' => '[]' },
        '2' => { 'hidden' => '[]', 'disabled' => '[]' }
      }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      expect(controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_err_a, '1')).to be true
      expect(controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_err_b, '2')).to be false
    end

    it 'returns true when field is in disabled exclusions' do
      payload = { item_id => { 'hidden' => '[]', 'disabled' => '["Quantity"]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_validation_error, item_id)

      expect(result).to be true
    end

    it 'returns false when item_id is not in field_exclusions from token' do
      payload = { '999' => { 'hidden' => '["Quantity"]', 'disabled' => '[]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_validation_error, item_id)

      expect(result).to be false
    end

    it 'returns false when field is only in optional (excluded from VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT)' do
      payload = { item_id => { 'hidden' => '[]', 'disabled' => '[]', 'optional' => '["Quantity"]' } }
      token = JWT.encode(payload, '', false, { algorithm: 'HS256' })

      result = controller_instance.send(:custom_validation_error_overridden_by_business_rules?, token, custom_validation_error, item_id)

      expect(result).to be false
    end
  end
end
