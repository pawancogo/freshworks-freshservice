# frozen_string_literal: true
require 'spec_helper'

# Extracted from items_controller_spec to avoid loading the full heavy controller spec for one example.
RSpec.describe Catalog::ItemsController, type: :controller do
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @category = create_service_category
  end

  before(:each) do
    login_admin
  end

  describe '#field update' do
    context 'field deletion when validation constraints are present' do
      before do
        Account.current.enable_service_catalog_custom_validation!
      end

      after do
        Account.current.clear_service_catalog_custom_validation!
      end

      let(:test_item) do
        item = create_service_item(@category.id)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field 1', name: 'cf_text_1_1' }),
          get_field({ type: :custom_text, label: 'Field 2', name: 'cf_text_2_1' }),
          get_field({ type: :custom_text, label: 'Field 3', name: 'cf_text_3_1' }),
          get_field({ type: :custom_text, label: 'Field 4', name: 'cf_text_4_1' }),
          get_field({ type: :custom_text, label: 'Field 5', name: 'cf_text_5_1' })
        ]
        item.save!
        item
      end

      let(:field1) { test_item.reload.fields.find { |f| f.name == 'cf_text_1_1' } }
      let(:field2) { test_item.reload.fields.find { |f| f.name == 'cf_text_2_1' } }
      let(:field3) { test_item.reload.fields.find { |f| f.name == 'cf_text_3_1' } }
      let(:field4) { test_item.reload.fields.find { |f| f.name == 'cf_text_4_1' } }
      let(:field5) { test_item.reload.fields.find { |f| f.name == 'cf_text_5_1' } }

      it 'should prevent deletion when field is referenced in validation constraint' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field2.deleted = true
        json_data = [field1, field2]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
          deleted_field_name: 'Field 2',
          referenced_fields: 'Field 1',
          count: 1)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should prevent archiving when field is referenced in validation constraint' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field2.field_options[:archived] = 'true'
        json_data = [field1, field2]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
          deleted_field_name: 'Field 2',
          referenced_fields: 'Field 1',
          count: 1)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should format two referenced fields correctly' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field3.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_3}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field2.deleted = true
        json_data = [field1, field2, field3]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
          deleted_field_name: 'Field 2',
          referenced_fields: 'Field 1 and Field 3',
          count: 2)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should format three referenced fields correctly' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field3.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_3}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field4.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_4}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field2.deleted = true
        json_data = [field1, field2, field3, field4]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields',
          deleted_field_name: 'Field 2',
          referenced_fields: 'Field 1, Field 3 and Field 4',
          count: 3)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should show up to 3 referenced fields and count remaining' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field3.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_3}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field4.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_4}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field5.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_5}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field2.deleted = true

        json_data = [field1, field2, field3, field4, field5]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expected_message = I18n.t('catalog.category.item.validation_constraint_references_fields_with_count',
          deleted_field_name: 'Field 2',
          referenced_fields: 'Field 1, Field 3, Field 4',
          remaining_count: 1)
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(flash['warning']).to eq(expected_message)
      end

      it 'should allow deletion when field is not referenced' do
        field1.deleted = true
        json_data = [field1, field2]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end

      it 'should pass validation when no fields are deleted or archived' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        json_data = [field1, field2]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end

      it 'should allow deletion when field is not referenced in any validation constraint' do
        field1.field_options.merge!(validation_type: 'custom', validation_constraint: "{{cf_text_1}} != '' && {{cf_text_2}} < 100", validation_error_message: 'The field is Invalid')
        field3.deleted = true
        json_data = [field1, field2, field3]

        put :update, params: {
          catalog_item: { category_id: @category.id, version: test_item.version },
          jsonData: json_data.to_json,
          id: test_item.display_id
        }

        expect(response).to have_http_status(:redirect)
        expect(flash['warning']).to be_nil
      end
    end
  end

  describe '#validate_custom_validation_limit' do
    before(:each) do
      Account.current.enable_service_catalog_custom_validation!
    end

    after(:each) do
      Account.current.clear_service_catalog_custom_validation!
    end

    context 'when fields with custom validation are within limit' do
      it 'does not call handle_item_errors with exactly 15 fields having custom validation' do
        fields = []
        15.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" })
          field[:field_options]['validation_constraint'] = '> 0'
          field[:field_options]['validation_error_message'] = 'Must be greater than 0'
          field[:field_options]['validation_type'] = 'custom'
          fields << field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: fields }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).not_to have_received(:handle_item_errors)
      end

      it 'does not call handle_item_errors with less than 15 fields having custom validation' do
        fields = []
        5.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" })
          field[:field_options]['validation_constraint'] = '> 0'
          field[:field_options]['validation_error_message'] = 'Must be greater than 0'
          field[:field_options]['validation_type'] = 'custom'
          fields << field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: fields }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).not_to have_received(:handle_item_errors)
      end

      it 'does not call handle_item_errors with 0 fields having custom validation' do
        fields = []
        5.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" })
          # No custom validation
          fields << field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: fields }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).not_to have_received(:handle_item_errors)
      end
    end

    context 'when fields with custom validation exceed limit' do
      it 'calls handle_item_errors with 16 fields having custom validation' do
        fields = []
        16.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" })
          field[:field_options]['validation_constraint'] = '> 0'
          field[:field_options]['validation_error_message'] = 'Must be greater than 0'
          field[:field_options]['validation_type'] = 'custom'
          fields << field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: fields }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).to have_received(:handle_item_errors).with(
          hash_including(
            type: :max_custom_validation_fields_limit_exceeded,
            params: { limit: Catalog::CustomValidationFieldValidator::MAX_CUSTOM_VALIDATION_FIELDS_LIMIT }
          )
        )
      end

      it 'calls handle_item_errors with more than 15 fields having custom validation' do
        fields = []
        20.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" })
          field[:field_options]['validation_constraint'] = '> 0'
          field[:field_options]['validation_error_message'] = 'Must be greater than 0'
          field[:field_options]['validation_type'] = 'custom'
          fields << field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: fields }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).to have_received(:handle_item_errors).with(
          hash_including(
            type: :max_custom_validation_fields_limit_exceeded,
            params: { limit: Catalog::CustomValidationFieldValidator::MAX_CUSTOM_VALIDATION_FIELDS_LIMIT }
          )
        )
      end
    end

    context 'when counting fields with custom validation' do
      it 'counts only fields with validation_constraint' do
        fields = []
        # Add 5 fields with validation_constraint
        5.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" }).with_indifferent_access
          field[:field_options]['validation_constraint'] = '> 0'
          fields << field
        end
        # Add 5 fields without custom validation
        5.times do |i|
          field = get_field({ type: :custom_text, label: "No Validation Field #{i}" }).with_indifferent_access
          fields << field
        end

        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: fields }))
        controller.send(:set_custom_validation_field_references)
        counts = controller.instance_variable_get(:@custom_validation_counts) || {}
        total = counts[:non_derived].to_i + counts[:derived].to_i
        expect(total).to eq(5)
      end

      it 'excludes deleted fields from count' do
        fields = []
        # Add 11 fields with custom validation, but mark 2 as deleted
        11.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" }).with_indifferent_access
          field[:field_options]['validation_constraint'] = '> 0'
          field[:deleted] = true if i >= 9 # Mark last 2 as deleted
          fields << field
        end

        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: fields }))
        controller.send(:set_custom_validation_field_references)
        counts = controller.instance_variable_get(:@custom_validation_counts) || {}
        total = counts[:non_derived].to_i + counts[:derived].to_i
        expect(total).to eq(9) # 11 total - 2 deleted = 9
      end

      it 'populates custom_validation_field_reference_hash for non-archived fields with validation' do
        field = get_field({ type: :custom_text, label: 'Validated Field' }).with_indifferent_access
        field[:field_options]['validation_constraint'] = '{{cf_other}} > 0'
        allow(controller).to receive(:field_being_archived?).with(field).and_return(false)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: [field] }))
        controller.send(:set_custom_validation_field_references)
        hash = controller.instance_variable_get(:@custom_validation_field_reference_hash)
        expect(hash).to have_key('Validated Field')
        expect(hash['Validated Field']).to be_present
      end

      it 'does not add to reference hash when field_being_archived? is true (line 696 unless branch)' do
        field = get_field({ type: :custom_text, label: 'Archived Validated' }).with_indifferent_access
        field[:field_options]['validation_constraint'] = '> 0'
        allow(controller).to receive(:field_being_archived?).with(field).and_return(true)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: [field] }))
        controller.send(:set_custom_validation_field_references)
        hash = controller.instance_variable_get(:@custom_validation_field_reference_hash)
        expect(hash).not_to have_key('Archived Validated')
        counts = controller.instance_variable_get(:@custom_validation_counts)
        expect(counts[:non_derived]).to eq(1)
      end

      it 'increments derived count when field has derived: true' do
        field = get_field({ type: :custom_text, label: 'Derived Field' }).with_indifferent_access
        field[:field_options]['validation_constraint'] = '> 0'
        field[:derived] = true
        allow(controller).to receive(:field_being_archived?).with(field).and_return(false)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: [field] }))
        controller.send(:set_custom_validation_field_references)
        counts = controller.instance_variable_get(:@custom_validation_counts)
        expect(counts[:derived]).to eq(1)
        expect(counts[:non_derived]).to eq(0)
      end

      it 'returns early when fields is not an array' do
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: nil }))
        controller.send(:set_custom_validation_field_references)
        counts = controller.instance_variable_get(:@custom_validation_counts)
        expect(counts[:non_derived]).to eq(0)
        expect(counts[:derived]).to eq(0)
      end
    end

    context 'when fields are nested in sections' do
      it 'counts nested fields with custom validation' do
        section_field = get_field({ type: :custom_dropdown }).with_indifferent_access
        section_field[:field_options]['isSection'] = true
        section_field[:fields] = []

        # Add 10 nested fields with custom validation
        10.times do |i|
          nested_field = get_field({ type: :custom_text, label: "Nested Field #{i}" }).with_indifferent_access
          nested_field[:field_options]['validation_constraint'] = '> 0'
          nested_field[:field_options]['validation_error_message'] = 'Error'
          nested_field[:field_options]['validation_type'] = 'custom'
          section_field[:fields] << nested_field
        end

        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: [section_field] }))
        controller.send(:set_custom_validation_field_references)
        counts = controller.instance_variable_get(:@custom_validation_counts) || {}
        total = counts[:non_derived].to_i + counts[:derived].to_i
        expect(total).to eq(10)
      end

      it 'calls handle_item_errors when nested fields exceed limit' do
        section_field = get_field({ type: :custom_dropdown }).with_indifferent_access
        section_field[:field_options]['isSection'] = true
        section_field[:fields] = []

        # Add 16 nested fields with custom validation to exceed limit of 15
        16.times do |i|
          nested_field = get_field({ type: :custom_text, label: "Nested Field #{i}" }).with_indifferent_access
          nested_field[:field_options]['validation_constraint'] = '> 0'
          nested_field[:field_options]['validation_error_message'] = 'Error'
          nested_field[:field_options]['validation_type'] = 'custom'
          section_field[:fields] << nested_field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: [section_field] }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).to have_received(:handle_item_errors).with(
          hash_including(
            type: :max_custom_validation_fields_limit_exceeded,
            params: { limit: Catalog::CustomValidationFieldValidator::MAX_CUSTOM_VALIDATION_FIELDS_LIMIT }
          )
        )
      end
    end

    context 'when fields are nested in dependent fields' do
      it 'counts level 2 and level 3 fields with custom validation' do
        dependent_field = get_field({ type: :nested_field }).with_indifferent_access
        # Add custom validation to level 2 field
        dependent_field[:fields].first[:field_options]['validation_constraint'] = '> 0'
        dependent_field[:fields].first[:field_options]['validation_error_message'] = 'Error'
        dependent_field[:fields].first[:field_options]['validation_type'] = 'custom'

        # Add custom validation to level 3 field
        dependent_field[:fields].first[:fields].first[:field_options]['validation_constraint'] = '> 0'
        dependent_field[:fields].first[:fields].first[:field_options]['validation_error_message'] = 'Error'
        dependent_field[:fields].first[:fields].first[:field_options]['validation_type'] = 'custom'

        # Add 8 more fields with custom validation (total: 2 nested + 8 = 10)
        fields = [dependent_field]
        8.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" }).with_indifferent_access
          field[:field_options]['validation_constraint'] = '> 0'
          field[:field_options]['validation_error_message'] = 'Error'
          field[:field_options]['validation_type'] = 'custom'
          fields << field
        end

        allow(controller).to receive(:params).and_return(ActionController::Parameters.new(catalog_item: { fields: fields }))
        controller.send(:set_custom_validation_field_references)
        counts = controller.instance_variable_get(:@custom_validation_counts) || {}
        total = counts[:non_derived].to_i + counts[:derived].to_i
        expect(total).to eq(10) # 2 nested (level 2 + level 3) + 8 top-level = 10
      end

      it 'calls handle_item_errors when nested dependent fields exceed limit' do
        dependent_field = get_field({ type: :nested_field }).with_indifferent_access
        # Add custom validation to level 2 field
        dependent_field[:fields].first[:field_options]['validation_constraint'] = '> 0'
        dependent_field[:fields].first[:field_options]['validation_error_message'] = 'Error'
        dependent_field[:fields].first[:field_options]['validation_type'] = 'custom'

        # Add custom validation to level 3 field
        dependent_field[:fields].first[:fields].first[:field_options]['validation_constraint'] = '> 0'
        dependent_field[:fields].first[:fields].first[:field_options]['validation_error_message'] = 'Error'
        dependent_field[:fields].first[:fields].first[:field_options]['validation_type'] = 'custom'

        # Add 14 more fields with custom validation to exceed limit (2 nested + 14 = 16 > 15)
        fields = [dependent_field]
        14.times do |i|
          field = get_field({ type: :custom_text, label: "Field #{i}" }).with_indifferent_access
          field[:field_options]['validation_constraint'] = '> 0'
          field[:field_options]['validation_error_message'] = 'Error'
          field[:field_options]['validation_type'] = 'custom'
          fields << field
        end

        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: fields }
          )
        )
        allow(controller).to receive(:handle_item_errors)

        controller.send(:set_custom_validation_field_references)
        controller.send(:validate_custom_validation_limit)

        expect(controller).to have_received(:handle_item_errors).with(
          hash_including(
            type: :max_custom_validation_fields_limit_exceeded,
            params: { limit: Catalog::CustomValidationFieldValidator::MAX_CUSTOM_VALIDATION_FIELDS_LIMIT }
          )
        )
      end
    end

    context 'when fields array is not an array' do
      it 'handles nil fields gracefully' do
        allow(controller).to receive(:render).and_return(true)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: nil }
          )
        )

        controller.send(:set_custom_validation_field_references)
        expect { controller.send(:validate_custom_validation_limit) }.not_to raise_error
      end

      it 'handles non-array fields gracefully' do
        allow(controller).to receive(:render).and_return(true)
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new(
            catalog_item: { fields: 'not_an_array' }
          )
        )

        controller.send(:set_custom_validation_field_references)
        expect { controller.send(:validate_custom_validation_limit) }.not_to raise_error
      end
    end

    context 'when counting fields with custom validation for field_validation_enabled?' do
      it 'correctly identifies fields with validation_constraint' do
        field = get_field({ type: :custom_text }).with_indifferent_access
        field[:field_options]['validation_constraint'] = '> 0'

        result = controller.send(:field_validation_enabled?, field)
        expect(result).to be true
      end

      it 'returns false for fields without custom validation' do
        field = get_field({ type: :custom_text }).with_indifferent_access

        result = controller.send(:field_validation_enabled?, field)
        expect(result).to be false
      end

      it 'handles fields with nil field_options' do
        field = get_field({ type: :custom_text }).with_indifferent_access
        field[:field_options] = nil

        result = controller.send(:field_validation_enabled?, field)
        expect(result).to be false
      end

      it 'handles fields with empty field_options' do
        field = get_field({ type: :custom_text }).with_indifferent_access
        field[:field_options] = {}
        result = controller.send(:field_validation_enabled?, field)
        expect(result).to be false
      end
    end
  end
end
