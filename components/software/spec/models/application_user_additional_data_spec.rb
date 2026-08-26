# frozen_string_literal: true
require_relative '../spec_helper'

RSpec.describe Cmdb::ApplicationUserAdditionalData, type: :model do
  include(Software::ApplicationsTestHelper)
  include(Software::ApplicationUsersTestHelper)

  context 'Populate additional usage data in dynamic columns - ' do
    Software::ApplicationUserConstants::DI_USAGE_SOURCES_BY_APP_NAME.each do |app_name, source|
      it("#{app_name}") do
        MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
        ref_software = Directory::Software.find_or_create_by(name: app_name)
        app = create_application(name: app_name, directory_ref_id: ref_software&.id)
        src = create_app_source(source)
        app.sources = [src]
        app.save
        expected_additional_data = construct_saas_app_user_additional_data(app.lookup_name)
        app_user = create_app_user(application: app, additional_data: expected_additional_data)
        usage_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMNS_BY_APP_NAME[app.lookup_name]&.deep_symbolize_keys
        app_user_additional_data = app_user.additional_data
        usage_columns.each do |key, column_mapping|
          column_name = column_mapping[:column_name]
          expected_value = get_value_by_key(expected_additional_data[:usage], key.to_s.split('_').map(&:capitalize).join(' '), column_mapping)
          actual_value = app_user_additional_data[column_name]
          if expected_value.is_a?(Hash)
            expected_value = expected_value.deep_symbolize_keys
            actual_value = actual_value.deep_symbolize_keys
          end
          expect(actual_value).to eq(expected_value), "Expected #{column_name} to be #{expected_value} but got #{actual_value} in additional_data"
        end
      end
    end

    it 'handles missing usage data gracefully' do
      app_name = 'Zoom'
      MemoizeUntil.clear_now_for(:day, :di_software_name_vs_ref_id)
      ref_software = Directory::Software.find_or_create_by(name: app_name)
      app = create_application(name: app_name, directory_ref_id: ref_software&.id)
      src = create_app_source(app_name)
      app.sources = [src]
      app.save

      # Expectation for additional_data: { 'usage' => [] }
      user_with_empty_array = create_app_user(application: app, additional_data: { usage: [] })
      # Assertions for additional_data: { 'usage' => [] }
      expect(user_with_empty_array.additional_data).to be_present
      expect(user_with_empty_array.additional_data.data).to eq({ 'usage' => [] })

      # Expectation for additional_data: { 'data' => {} }
      user_with_empty_hash = create_app_user(application: app, additional_data: { data: {} })
      # Assertions for additional_data: { 'data' => {} }
      expect(user_with_empty_hash.additional_data).to be_present
      expect(user_with_empty_hash.additional_data.data).to eq({})

      # Expectation for additional_data: { }
      user_with_empty_hash = create_app_user(application: app, additional_data: { })
      # Assertions for additional_data: { 'data' => {} }
      expect(user_with_empty_hash.additional_data).to be_present
      expect(user_with_empty_hash.additional_data.data).to eq(nil)

      # Added for coverage default case
      described_class.new.send(:get_dynamic_column_value, {}, '')
    end
  end
end
