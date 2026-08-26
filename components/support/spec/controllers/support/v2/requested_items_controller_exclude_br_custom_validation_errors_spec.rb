# frozen_string_literal: true

require 'spec_helper'

describe Support::V2::RequestedItemsController, type: :controller do
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @account.features.service_catalog.create
    @category = create_service_category
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#exclude_br_custom_validation_errors' do
    let_it_be(:catalog_item) { create_service_item(@category.id) }

    before do
      controller.instance_variable_set(:@item, catalog_item)
    end

    # Classification: High Importance
    # Type: Happy Path
    # Scenario: JWT-derived exclusions list the failing field for this catalog item id
    # Impact: custom_validation errors are cleared so BR-allowed updates are not blocked incorrectly
    it 'deletes custom_validation errors for field api names listed for this catalog item id' do
      errors = ActiveModel::Errors.new(OpenStruct.new)
      errors.add(:cf_hidden, :custom_validation, message: 'bad')
      validator = instance_double(RequestedItemValidation, errors: errors)

      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(
          controller.send(:cname) => { 'custom_fields' => {} },
          ApiRequestedItemsHelper::BR_TOKEN_PARAM => 'jwt-token'
        )
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).with(
        'jwt-token',
        Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT
      ).and_return({ catalog_item.id.to_s => ['cf_hidden'] })

      controller.send(:exclude_br_custom_validation_errors, validator)

      expect(errors).to be_empty
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: No BR exclusion token (nil) so field_exclusions yields nothing
    # Impact: Validator errors must remain; no silent dropping of custom_validation failures
    it 'does nothing when field_exclusions from JWT is blank' do
      errors = ActiveModel::Errors.new(OpenStruct.new)
      errors.add(:cf_hidden, :custom_validation, message: 'bad')
      validator = instance_double(RequestedItemValidation, errors: errors)

      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(controller.send(:cname) => {})
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).with(
        nil,
        Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT
      ).and_return(nil)

      controller.send(:exclude_br_custom_validation_errors, validator)

      expect(errors).not_to be_empty
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: Exclusions apply to a different catalog item id than @item
    # Impact: Errors for this item stay; prevents cross-item exclusion from hiding real failures
    it 'does not delete errors for fields not listed for this item id' do
      errors = ActiveModel::Errors.new(OpenStruct.new)
      errors.add(:cf_hidden, :custom_validation, message: 'bad')
      validator = instance_double(RequestedItemValidation, errors: errors)

      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(
          controller.send(:cname) => {},
          ApiRequestedItemsHelper::BR_TOKEN_PARAM => 'jwt-token'
        )
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).with(
        'jwt-token',
        Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT
      ).and_return(
        { '999999999' => ['cf_hidden'] }
      )

      controller.send(:exclude_br_custom_validation_errors, validator)

      expect(errors).not_to be_empty
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Exclusion list contains empty or whitespace entries alongside real field api names
    # Impact: Only named fields are stripped; other custom_validation errors remain enforced
    it 'skips blank field names in the exclusion list but still deletes non-blank matches' do
      record = OpenStruct.new
      errors = ActiveModel::Errors.new(record)
      errors.add(:cf_hidden, :custom_validation, message: 'bad')
      errors.add(:cf_other, :custom_validation, message: 'also bad')
      validator = instance_double(RequestedItemValidation, errors: errors)

      allow(controller).to receive(:params).and_return(
        ActionController::Parameters.new(
          controller.send(:cname) => {},
          ApiRequestedItemsHelper::BR_TOKEN_PARAM => 'jwt-token'
        )
      )
      allow(controller).to receive(:field_exclusions_for_custom_validation).with(
        'jwt-token',
        Ticket::BrCustomValidationExclusionConcern::VALIDATION_EXCLUSION_LIST_FOR_BR_CONFLICT
      ).and_return({ catalog_item.id.to_s => ['', 'cf_hidden', '   '] })

      controller.send(:exclude_br_custom_validation_errors, validator)

      expect(errors[:cf_hidden]).to be_empty
      expect(errors[:cf_other]).not_to be_empty
    end
  end
end
