# frozen_string_literal: true
require_relative '../../../spec_helper'
require Rails.root.join('components/service_catalog/spec/helpers/shared_fields_helper.rb')
RSpec.describe ReferenceForm::ServiceObjects::SanitizeField, type: :integration do
  include SharedFieldsHelper
  include Catalog::ItemHelper

  context '#merge_field_options' do
    it 'should merge field options when update field is present' do
      form = Workspace.current.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, shared_field)
      field = { id: 'abcd', field_options: { 'a' => 'b' }}
      sanitize_field.send(:merge_field_options, field)
      assert_equal(field[:field_options], { 'a' => 'b' }.merge(shared_field.field_options))
    end

    it 'should not merge field options when update_field is not present' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_three_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = { id: 'abcd', field_options: { a: 'a' }}
      sanitize_field.send(:merge_field_options, field)
      assert_equal(field, { id: 'abcd', field_options: { a: 'a' }})
    end
  end

  context '#fetch_level_field' do
    it 'should fetch level 1 field of a 3 level nested field' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_three_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { id: form.fields.last.id })
      assert_equal(field.id, form.fields.last.id)
    end

    it 'should fetch level 2 field of a 3 level nested field' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_three_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { id: form.fields.last.fields.first.id })
      assert_equal(field.id, form.fields.last.fields.first.id)
    end

    it 'should fetch level 3 field of a 3 level nested field' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_three_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { id: form.fields.last.fields.first.fields.first.id })
      assert_equal(field.id, form.fields.last.fields.first.fields.first.id)
    end

    it 'should fetch level 1 field of a 2 level nested field' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_two_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { id: form.fields.last.id })
      assert_equal(field.id, form.fields.last.id)
    end

    it 'should fetch level 2 field of a 2 level nested field' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_two_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { id: form.fields.last.fields.first.id })
      assert_equal(field.id, form.fields.last.fields.first.id)
    end

    it 'should return nil if id is blank' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_three_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { test: form.fields.last.id })
      assert_equal(field, nil)
    end

    it 'should return nil if level 2 field is blank' do
      form = Workspace.current.service_catalog_reference_form
      shared_field = form.create_field(type: 1010, label: Faker::Name.name, required: false, field_options: construct_create_field_params(field_type: :custom_decimal)[:field_options])
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, shared_field)
      field = sanitize_field.send(:fetch_level_field, { id: 'abcd' })
      assert_equal(field, nil)
    end

    it 'should return nil if id is invalid for a 2 level field' do
      form = Workspace.current.service_catalog_reference_form
      nested_field = nested_field_two_level
      nested_field.delete(:id)
      form.fields = [nested_field]
      form.save!
      sanitize_field = ReferenceForm::ServiceObjects::SanitizeField.new({}, form.fields.last)
      field = sanitize_field.send(:fetch_level_field, { id: 'abcd' })
      assert_equal(field, nil)
    end
  end

  context '#sanitize_lookup_field' do
    let(:service) { ReferenceForm::ServiceObjects::SanitizeField.new({}) }

    it 'sets ITAM link when data_source is an ITAM data_source id' do
      field = {
        type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_options: { conditions: {}, data_source: 10 }
      }

      service.send(:sanitize_field_specific, field)

      assert_equal(LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID['10'], field[:field_options][:link])
    end

    it 'sets default lookup link when data_source is not an ITAM data_source id' do
      field = {
        type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
        field_options: { conditions: {}, data_source: 1 }
      }

      service.send(:sanitize_field_specific, field)

      assert_equal(LookupFields::Constants::LOOKUP_LINK, field[:field_options][:link])
    end

    it 'sets ITAM link for multi lookup when data_source is an ITAM id' do
      field = {
        type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup],
        field_options: { conditions: [], data_source: '11' }
      }

      service.send(:sanitize_field_specific, field)

      assert_equal(LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID['11'], field[:field_options][:link])
    end
  end
end
