# frozen_string_literal: true
require_relative '../../spec_helper'

describe Software::ExportColumnsProvider do
  include Software::ExportColumnsProviderTestHelper
  include Software::ApplicationsTestHelper

  let(:software_export_params) do
    {
       "export_type": 'applications',
       "filter": '[{"condition":"status_id","operator":"is_in","value":"managed"}]'
    }
  end

  let(:software_installation_export_params) do
    {
       "export_type": 'application_installations',
       "application_id": '1'
    }
  end

  let(:asset_installation_export_params) do
    {
       "export_type": 'asset_installations',
       "asset_id": '1'
    }
  end

  let(:software_user_export_params) do
    {
       "export_type": 'application_users',
       "application_id": '0'
    }
  end

  let(:test_application) { create_application }

  context 'software export columns' do

    it 'should return columns without workspace_name field in single workspace mode' do
      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_export_params})

      expected_columns = software_export_columns(['workspace_name'])
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return columns without contract_value field if agent does not have view_contract access' do
      allow_any_instance_of(Software::ExportColumnsProvider).to receive(:user_has_view_contracts_privilege?).and_return(false)

      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_export_params})

      expected_columns = software_export_columns(%w[workspace_name contract_value])
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return columns without contract_value field if filter does not contain managed status' do
      export_params = {
           "export_type": 'applications',
           "filter": '[]'
      }

      actual_columns = described_class.call({account: @account, user: @agent, export_params: export_params})

      expected_columns = software_export_columns(%w[workspace_name contract_value])
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return columns with workspace_name field in multiworkspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)

      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_export_params})

      expected_columns = software_export_columns
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return custom fields present in the account' do
      custom_field1_name, custom_field2_name = "test_dropdown_#{Time.now.to_i}", "test_boolean_#{Time.now.to_i}"
      custom_field1_hash = { label: custom_field1_name, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], default: false, required: false, custom_field_choices_attributes: [
                             {
                               value: 'value1',
                               position: 1
                             },
                             {
                               value: 'value2',
                               position: 2
                             }
                             ]
                          }
      custom_field2_hash = { label: custom_field2_name, type:ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox], default: false, required: false }
      custom_field1 = @account.cmdb_application_form.create_field(custom_field1_hash)
      custom_field2 = @account.cmdb_application_form.create_field(custom_field2_hash)

      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_export_params})

      expect(actual_columns[:custom_fields]).not_to be_empty
      expect(actual_columns[:custom_fields]).to be_eql(software_custom_fields)
    ensure
      @account.cmdb_application_form.delete_field(custom_field1.id)
      @account.cmdb_application_form.delete_field(custom_field2.id)
    end
  end

  context 'software_installation export columns' do

    it 'should return columns' do
      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_installation_export_params})

      expected_columns = software_installation_export_columns
      expect(actual_columns).to be_eql(expected_columns)

    end
  end

  context 'asset installation export columns' do

    it 'should return columns' do
      actual_columns = described_class.call({account: @account, user: @agent, export_params: asset_installation_export_params})

      expected_columns = asset_installation_export_columns
      expect(actual_columns).to be_eql(expected_columns)

    end
  end

  context 'software user export columns' do

    it 'should return columns with usage percentage field if saas_management is enabled for an account', focus: true do
      allow_any_instance_of(Account).to receive(:saas_management_enabled?).and_return(true)

      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_user_export_params})

      expected_columns = software_user_export_columns([], nil)
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return columns without license name field if agent does not have view_contract access', focus: true do
      allow_any_instance_of(Software::ExportColumnsProvider).to receive(:user_has_view_contracts_privilege?).and_return(false)

      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_user_export_params})

      expected_columns = software_user_export_columns(['license_name'], nil)
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return columns with department name as company in msp mode' do
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)
      actual_columns = described_class.call({account: @account, user: @agent, export_params: software_user_export_params})

      expected_columns = software_user_export_columns([], nil)
      expect(actual_columns).to be_eql(expected_columns)
      expect(actual_columns[:default_fields].find { |c| c[:value] == 'user_department_name' }[:label]).to be_eql(I18n.t('problem_fields.fields.department_msp'))
    end

    it 'should return columns with additional fields for ms365 app', focus: true do
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return('microsoft 365')

      export_params = {
        "export_type": 'application_users',
        "application_id": "#{test_application.id}"
      }

      actual_columns = described_class.call({account: @account, user: @agent, export_params: export_params})

      expected_columns = software_user_export_columns([], 'microsoft 365')
      expect(actual_columns).to be_eql(expected_columns)
    end

    it 'should return columns with additional fields for box app', focus: true do
      allow_any_instance_of(Cmdb::Application).to receive(:lookup_name).and_return('box')

      export_params = {
        "export_type": 'application_users',
        "application_id": "#{test_application.id}"
      }

      actual_columns = described_class.call({account: @account, user: @agent, export_params: export_params})

      expected_columns = software_user_export_columns([], 'box')
      expect(actual_columns).to be_eql(expected_columns)
    end

  end

  context 'Exception case' do

    it 'should log and raise an error if exception has occurred' do
      allow_any_instance_of(Software::ExportColumnsProvider).to receive(:application_export_columns).and_raise(StandardError)
      expect(Rails.logger).to receive(:error).with(/Exception on fetching the export columns for type:application of account_id/).at_least(:once)

      expect { described_class.call({account: @account, user: @agent, export_params: software_export_params}) }.to raise_error(StandardError)
    end

  end

end
