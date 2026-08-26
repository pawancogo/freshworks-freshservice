# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Client, type: :model , account_mode: :msp do
  include WorkspaceTestHelper
  include ClientHelper

  let(:account) { @account.make_current }
  let(:workspace_form) { @account.workspace_form }
  let(:workspace_strategy) { instance_double('ClientWorkspaceStrategy') }

  before do
    allow(Client).to receive(:account).and_return(account)
    allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
    allow(account).to receive(:organisation_domain).and_return('xyz.myfreshworks.dev')
    allow(workspace_form).to receive(:custom_non_dropdown_fields).and_return([])
  end

  describe 'associations' do
    it { is_expected.to have_one(:workspace_strategy).dependent(:destroy) }
    it { is_expected.to accept_nested_attributes_for(:workspace_strategy) }
  end

  describe '#human_display_id' do
    let(:client) { described_class.new(display_id: '123') }

    it 'returns formatted display ID' do
      expect(client.human_display_id).to eq('CLI-123')
    end
  end

  describe '#custom_form' do
    let(:client) { described_class.new }
    let(:form) { instance_double('WorkspaceForm') }

    before do
      allow(account).to receive(:workspace_form_from_cache).and_return(form)
    end

    it 'caches and returns the workspace form' do
      expect(client.custom_form).to eq(form)
      expect(client.instance_variable_get(:@custom_form)).to eq(form)
    end
  end

  describe '#set_flexifield_form_id' do
    let(:client) { described_class.new }
    let(:custom_form) { instance_double('WorkspaceForm', id: 1) }
    before do
      allow(client).to receive(:custom_form).and_return(custom_form)
      client.instance_variable_set(:@custom_form, custom_form)
    end

    it 'sets the flexifield form id to the custom form id' do
      # This method is not defined in the model and is being handled with dynamic method.
      # It will be called internally by formserv and we shouldn't explicitly call it.
      # Added this just to have coverage
      expect { client.set_flexifield_form_id }.to raise_error(NoMethodError)
    end
  end

  describe 'method missing functionality' do
    let(:client) { described_class.new }
    let(:workspace_strategy) { instance_double('ClientWorkspaceStrategy') }
    let(:location) { instance_double('Cmdb::Location') }
    let(:address) { instance_double('Address') }

    before do
      allow(client).to receive(:workspace_strategy).and_return(workspace_strategy)
      allow(workspace_strategy).to receive(:location).and_return(location)
      allow(location).to receive(:address).and_return(address)
    end

    context 'with primary contact fields' do
      before do
        allow(workspace_strategy).to receive(:primary_contact).and_return({})
        allow(workspace_strategy).to receive(:primary_contact=)
      end

      Client::PRIMARY_CONTACT_FIELD_MAPPING.each do |method, field|
        it "handles #{method} getter" do
          allow(workspace_strategy).to receive(:primary_contact).and_return(field => 'test_value')
          expect(client.send(method)).to eq('test_value')
        end

        it "handles #{method} getter with data nil" do
          allow(workspace_strategy).to receive(:primary_contact).and_return(nil)
          expect(client.send(method)).to eq(nil)
        end

        it "handles #{method} setter" do
          expect(workspace_strategy).to receive(:primary_contact=).with({ field => 'new_value' })
          client.send("#{method}=", 'new_value')
        end
      end
    end

    describe '#respond_to_missing?' do
      let(:client) { described_class.new }
      let(:location) { instance_double('Cmdb::Location') }

      before do
        allow(workspace_form).to receive(:custom_fields).and_return([])
      end

      it 'returns true for a primary contact field' do
        expect(client.respond_to?(:p_c_first_name)).to be true
      end

      it 'returns true for a location field' do
        expect(client.respond_to?(:loc_name)).to be true
      end

      it 'returns true for a location address field' do
        expect(client.respond_to?(:loc_address)).to be true
      end

      it 'returns false for an undefined method' do
        expect(client.respond_to?(:undefined_method)).to be false
      end
    end

    context 'with location address fields' do

      before do
        allow(address).to receive(:[]).with(anything).and_return('test_value')
      end

      Client::LOCATION_ADDRESS_FIELD_MAPPING.each do |method, field|
        it "handles #{method} getter" do
          expect(client.send(method)).to eq('test_value')
        end

        it "handles #{method} getter with data nil" do
          allow(location).to receive(:address).and_return(nil)
          expect(client.send(method)).to eq(nil)
        end

        it "handles #{method} getter with data nil" do
          allow(workspace_strategy).to receive(:location).and_return(nil)
          expect(client.send(method)).to eq(nil)
        end

        it "handles #{method} setter" do
          expect(address).to receive(:[]=).with(field, 'new_value')
          client.send("#{method}=", 'new_value')
        end
      end
    end

    context 'with location setter methods' do

      before do
        allow(client).to receive(:location).and_return(location)
        allow(client).to receive(:location=)
        allow(workspace_form).to receive(:custom_fields).and_return([])
      end

      it 'handles setting location fields' do
        expect(location).to receive(:[]=).with('name', 'New Location')
        client.loc_name = 'New Location'
      end
    end

    context 'with location address setter methods' do
      let(:location) { instance_double('Cmdb::Location') }
      let(:address) { instance_double('Address') }

      before do
        allow(client).to receive(:location).and_return(location)
        allow(location).to receive(:address).and_return(address)
        allow(location).to receive(:build_address).and_return(address)
        allow(workspace_form).to receive(:custom_fields).and_return([])
      end

      it 'handles setting address fields on existing address' do
        expect(address).to receive(:[]=).with('address1', '123 Street')
        client.loc_address = '123 Street'
      end

      it 'handles setting address fields when address is not present' do
        allow(location).to receive(:address).and_return(nil)
        expect(address).to receive(:[]=).with('address1', '123 Street')
        client.loc_address = '123 Street'
      end
    end

    it 'raises NoMethodError for undefined methods' do
      allow(workspace_form).to receive(:custom_fields).and_return([])
      expect { client.undefined_method }.to raise_error(NoMethodError)
    end
  end

  context 'with location fields' do
    let(:client) { described_class.new }
    let(:location) { instance_double('Cmdb::Location') }

    before do
      allow(client).to receive(:workspace_strategy).and_return(workspace_strategy) # Ensure strategy is set
      allow(workspace_strategy).to receive(:location).and_return(location) # Ensure location exists
      allow(workspace_strategy).to receive(:location=) # Allow setter
      allow(location).to receive(:[]).with(anything).and_return('test_value') # Stub getter
    end

    Client::LOCATION_FIELD_MAPPING.each do |method, field|
      it "handles #{method} getter" do
        expect(client.send(method)).to eq('test_value')
      end

      it "handles #{method} getter with data nil" do
        allow(workspace_strategy).to receive(:location).and_return(nil)
        expect(client.send(method)).to eq(nil)
      end

      it "handles #{method} setter" do
        expect(location).to receive(:[]=).with(field, 'new_value')
        client.send("#{method}=", 'new_value')
      end
    end
  end

  describe '#custom_field_aliases' do
    let(:client) { described_class.new }
    let(:custom_fields) { [double('CustomField', name: 'field1'), double('CustomField', name: 'field2')] }

    before do
      allow(client).to receive(:custom_form).and_return(workspace_form)
      allow(workspace_form).to receive(:custom_fields).and_return(custom_fields)
    end

    it 'returns custom field aliases' do
      expect(client.custom_field_aliases).to eq(%w[field1 field2])
    end
  end

  describe '#custom_fields' do
    let(:client) { described_class.new }
    let(:custom_field_data) { { 'cf_field1' => 'value1', 'cf_field2' => 'value2' } }

    before do
      allow(client).to receive(:custom_field).and_return(custom_field_data)
    end

    it 'returns custom fields' do
      expect(client.custom_fields).to eq({ 'field1' => 'value1', 'field2' => 'value2' })
    end
  end

  describe '#template_type' do
    let(:client) { described_class.new }

    it 'returns default template type if not set' do
      expect(client.template_type).to eq(Workspace::TEMPLATE_TYPE[:it])
    end

    it 'returns set template type' do
      client[:template_type] = Workspace::TEMPLATE_TYPE[:hr]
      expect(client.template_type).to eq(Workspace::TEMPLATE_TYPE[:hr])
    end
  end

  describe '#update_associations' do
    let(:client) { described_class.new }
    let(:workspace_strategy) { instance_double('ClientWorkspaceStrategy') }

    before do
      allow(client).to receive(:workspace_strategy).and_return(workspace_strategy)
    end

    it 'saves workspace strategy when changed' do
      allow(workspace_strategy).to receive(:changed?).and_return(true)
      expect(workspace_strategy).to receive(:save)
      client.send(:update_associations)
    end

    it 'does not save workspace strategy when unchanged' do
      allow(workspace_strategy).to receive(:changed?).and_return(false)
      expect(workspace_strategy).not_to receive(:save)
      client.send(:update_associations)
    end
  end

  describe '#ensure_workspace_strategy' do
    let(:client) { described_class.new(display_id: '123') }

    context 'when client is a new record' do
      before do
        allow(client).to receive(:new_record?).and_return(true)
        allow(client).to receive(:workspace_strategy).and_return(nil)
      end

      it 'initializes workspace strategy' do
        expect(ClientWorkspaceStrategy).to receive(:new).with(workspace_id: 123)
        client.send(:ensure_workspace_strategy)
      end
    end

    context 'when client is not a new record' do
      before do
        allow(client).to receive(:new_record?).and_return(false)
      end

      it 'does not initialize workspace strategy' do
        expect(ClientWorkspaceStrategy).not_to receive(:new)
        client.send(:ensure_workspace_strategy)
      end
    end
  end

  describe 'integration with custom fields' do
    let(:client) { described_class.new }
    let(:custom_form) { instance_double('WorkspaceForm') }
    let(:custom_fields) { [double('CustomField', name: 'cf_test_field')] }

    before do
      allow(account).to receive(:workspace_form_from_cache).and_return(custom_form)
      allow(custom_form).to receive(:custom_fields).and_return(custom_fields)
      allow(custom_form).to receive(:id).and_return(1)
    end

    it 'handles custom field' do
      allow(custom_form).to receive(:to_ff_field).with('test_field').and_return('cf_test_field')
      allow(custom_form).to receive(:to_ff_field).with('cf_test_field').and_return('test_field')
      allow(custom_form).to receive(:ff_aliases).and_return(['test_field'])
      allow(custom_form).to receive(:active_custom_multi_select_fields).and_return([])
      allow_any_instance_of(WorkspaceFormFieldTextData).to receive(:retrieve_serialized_blob).and_return(:blob)
      allow_any_instance_of(WorkspaceFormFieldTextData).to receive(:read_attribute).with(:blob).and_return({ 'cf_test_field': 'test_value' })
      expect_any_instance_of(WorkspaceFormFieldTextData).to receive(:set_ff_value).and_return(nil)
      client.cf_test_field = 'test_value'
    end
  end

  describe '.allowed_states' do
    it 'returns array of allowed states' do
      expected_states = [
        Workspace::WORKSPACE_STATE[:active],
        Workspace::WORKSPACE_STATE[:archived],
        Workspace::WORKSPACE_STATE[:inactive]
      ].freeze

      expect(described_class.allowed_states).to eq(expected_states)
    end
  end

  describe 'scopes' do
    it 'defines archived scope' do
      expect(described_class.archived.to_sql).to include("`state` = #{Client::ARCHIVED_STATE}")
    end

    it 'defines visible scope' do
      expect(described_class.visible.to_sql).to include("state != '#{Client::ARCHIVED_STATE}'")
    end

    it 'defines default_visibility scope' do
      expected_conditions = [
        "template_type != '#{Client::WORKSPACE_GLOBAL_TEMPLATE}'",
        "state = '#{Client::ACTIVE_STATE}'"
      ]
      sql = described_class.default_visibility.to_sql
      expected_conditions.each do |condition|
        expect(sql).to include(condition)
      end
    end
  end

  describe '#create_or_update_workspace_at_fid' do
    let(:org_domain) { account.organisation_domain }
    let(:client) { described_class.new }
    let(:workspace_identifier_attributes) { client.workspace_identifier_attributes }
    let(:freshid_workspace_attributes) { client.freshid_workspace_attributes }
    let(:create_workspace_attributes) { client.create_workspace_attributes }
    let(:updated_workspace_attributes) { client.updated_workspace_attributes }

    before do
      allow(Freshid::V2::Models::Workspace).to receive(:get_workspace).and_return(fid_workspace)
    end

    context 'when workspace does not exist in FreshID' do
      let(:fid_workspace) { nil }

      it 'verify the workspace type' do
        # msp account
        expect(WorkspaceStrategies::Helpers::Workspace.fetch('workspace_type')).to eq(::Workspace::MSP_WORKSPACE_TYPE)

        # itsm account
        allow(account).to receive(:mode).and_return('itsm')
        expect(WorkspaceStrategies::Helpers::Workspace.fetch('workspace_type')).to eq(::Workspace::ESM_WORKSPACE_TYPE)
      end

      it 'creates a new workspace in FreshID' do
        allow(client).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(Freshid::V2::Models::Workspace).to receive(:create).and_return(true)
        expect(Freshid::V2::Models::Workspace).to receive(:create).with(freshid_workspace_attributes.merge(create_workspace_attributes), org_domain)
        client.create_or_update_workspace_at_fid
      end

      it 'raises an error if creation fails' do
        allow(client).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
        allow(Freshid::V2::Models::Workspace).to receive(:create).and_return(false)
        expect { client.create_or_update_workspace_at_fid }.to raise_error(RuntimeError, 'Failed to create workspace')
      end

      it 'creates a new workspace in FreshID for a update' do
        allow(client).to receive(:transaction_include_any_action?).with([:create]).and_return(false)
        allow(client).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
        # when the workspace does not exist in FreshID
        allow(Freshid::V2::Models::Workspace).to receive(:get_workspace).and_return(nil)
        allow(Freshid::V2::Models::Workspace).to receive(:create).and_return(true)
        expect(Freshid::V2::Models::Workspace).to receive(:create).with(freshid_workspace_attributes.merge(create_workspace_attributes), org_domain)
        client.create_or_update_workspace_at_fid
      end
    end

    context 'when workspace exists in FreshID' do
      let(:fid_workspace) { instance_double(Freshid::V2::Models::Workspace) }

      it 'updates the existing workspace in FreshID' do
        allow(fid_workspace).to receive(:update).and_return(true)
        workspace_details = freshid_workspace_attributes.merge(updated_workspace_attributes).except(:product_account_id)
        expect(fid_workspace).to receive(:update).with(workspace_identifier_attributes.merge(workspace_details: workspace_details), org_domain)
        client.create_or_update_workspace_at_fid
      end

      it 'raises an error if update fails' do
        allow(fid_workspace).to receive(:update).and_return(false)
        expect { client.create_or_update_workspace_at_fid }.to raise_error(ActiveRecord::Rollback)
      end
    end
  end

  describe '#delete_workspace_at_fid' do
    let(:org_domain) { account.organisation_domain }
    let(:client) { described_class.new }
    let(:workspace_identifier_attributes) { client.workspace_identifier_attributes }
    let(:fid_workspace) { instance_double(Freshid::V2::Models::Workspace) }

    before do
      allow(Freshid::V2::Models::Workspace).to receive(:get_workspace).and_return(fid_workspace)
    end

    it 'deletes the workspace in FreshID' do
      destroy_response = { status: true }
      expect(fid_workspace).to receive(:destroy).with(workspace_identifier_attributes, org_domain).and_return(destroy_response)
      expect(Users::Permissions::VersionManager).to receive(:increment_if_successful).with(destroy_response)
      client.delete_workspace_at_fid
    end

    it 'skip delete the workspace in FreshID when nil' do
      # when the workspace does not exist in FreshID
      allow(Freshid::V2::Models::Workspace).to receive(:get_workspace).and_return(nil)
      # expect no destroy calls
      expect(fid_workspace).not_to receive(:destroy)
      expect(Users::Permissions::VersionManager).not_to receive(:increment_if_successful)
      client.delete_workspace_at_fid
    end
  end

  describe '#workspace_identifier_attributes' do
    let(:client) { described_class.new }
    it 'returns the correct workspace identifier attributes' do
      expect(client.workspace_identifier_attributes).to eq({
        product_account_id: client.account_id.to_s,
        workspace_identifier: {
          product_workspace_id: client.id.to_s
        }
      })
    end
  end

  describe '#freshid_workspace_attributes' do
    let(:client) { described_class.new }
    it 'returns the correct FreshID workspace attributes' do
      expect(client.freshid_workspace_attributes).to eq({
        product_account_id: client.account_id.to_s,
        product_workspace_id: client.id.to_s,
        name: client.name,
        product_display_id: client.display_id.to_s,
        state: client.state_name.upcase,
        template_type: client.template_type,
        is_domain_validation_enabled: false,
        workspace_extensions: {},
        workspace_strategy_request: {
          workspace_type: Workspace::MSP_WORKSPACE_TYPE
        }
      })
    end
  end

  describe '#create_workspace_attributes' do
    let(:client) { described_class.new }
    it 'returns the correct attributes for creating a workspace' do
      expect(client.create_workspace_attributes).to eq({
        allowed_email_domain_suffix: client.new_helpdesk_permissible_domains || [],
        primary: client.primary ? 1 : 0,
        restricted: client.restricted ? 1 : 0
      })
    end
  end

  describe '#updated_workspace_attributes' do
    let(:client) { described_class.new }
    it 'returns the correct attributes for updating a workspace' do
      expect(client.updated_workspace_attributes).to eq({
        add_email_domain_suffix: client.new_helpdesk_permissible_domains || [],
        remove_email_domain_suffix: client.removed_helpdesk_permissible_domains || [],
        primary_value: client.primary ? 1 : 0,
        restricted_value: client.restricted ? 1 : 0
      })
    end
  end

  context 'when primary value is changed' do
    let(:client) { described_class.new(primary: true) }

    it 'updates the primary value correctly' do
      expect(client.create_workspace_attributes[:primary]).to eq(1)
      expect(client.updated_workspace_attributes[:primary_value]).to eq(1)
    end
  end

  context 'when restricted value is changed' do
    let(:client) { described_class.new(restricted: true) }

    it 'updates the restricted value correctly' do
      expect(client.create_workspace_attributes[:restricted]).to eq(1)
      expect(client.updated_workspace_attributes[:restricted_value]).to eq(1)
    end
  end

  context 'when portal workspace_setting is not persisted' do
    let(:client) { described_class.new }
    let(:portal_id) { Faker::Number.number(digits: 2) }
    let(:mock_user) { instance_double(User, id: Faker::Number.number(digits: 2)) }

    it 'adds an error to client object' do
      allow(User).to receive(:current).and_return(mock_user)
      setting_errors = double('Errors', full_messages: ['Setting is invalid'])
      setting = double('WorkspaceSetting', persisted?: false, errors: setting_errors)

      allow(client).to receive(:create_portal_setting).with(setting_id: portal_id, created_by: mock_user.id).and_return(setting)
      client.send(:create_portal_association, portal_id)
      expect(client.errors[:support_portal_id]).to include('Unable to save portal  Setting is invalid')
    end
  end

  describe '#collect_model_changes_v2' do
    let(:client) { described_class.new }
    let(:custom_field) do
      instance_double('WorkspaceFormField',
                      name: 'cf_test',
                      column_name: 'cf_test',
                      label: 'Test Field',
                      field_type: :custom_text,
                      date_only?: false
      )
    end
    # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
    let(:flexifield) { instance_double('WorkspaceFormFieldData') }
    let(:flexifield_1) { instance_double('WorkspaceFormFieldTextData') }
    let(:custom_form) { instance_double('WorkspaceForm') }
    let(:dropdown_field) do
      instance_double('WorkspaceFormField',
                      name: 'cf_dropdown',
                      column_name: 'cf_dropdown',
                      label: 'Dropdown Field',
                      field_type: :custom_dropdown,
                      choices: [
                        double('Choice', id: 1, value: 'Option 1'),
                        double('Choice', id: 2, value: 'Option 2')
                      ],
                      date_only?: false
      )
    end
    before do
      allow(client).to receive(:account).and_return(account)
      allow(account).to receive(:workspace_form_from_cache).and_return(custom_form)
      allow(custom_form).to receive(:custom_fields).and_return([custom_field])
      allow(client).to receive(:custom_field_name_to_field).and_return({ 'cf_test' => custom_field, 'cf_dropdown' => dropdown_field })
      allow(client).to receive(:flexifield).and_return(flexifield)
      allow(client).to receive(:flexifield_1).and_return(flexifield_1)
      allow(flexifield).to receive(:changed?).and_return(true)
      allow(flexifield).to receive(:changes).and_return({ 'cf_test' => %w[old new], 'cf_dropdown' => [1, 2] })
      allow(flexifield_1).to receive(:changed?).and_return(false)
    end
    # rubocop:enable Cop/CopDisableFinder, Naming/VariableNumber

    it 'collects changes for custom fields' do
      client.send(:collect_model_changes_v2)
      expect(client.instance_variable_get(:@central_changes)).to include(:custom_fields)
      changes = client.instance_variable_get(:@central_changes)[:custom_fields]
      expect(changes.first).to include(
        name: 'cf_test',
        column: 'cf_test',
        label: 'Test Field',
        type: 'text',
        value: %w[old new],
        api_name: 'test'
      )
    end

    context 'when an error occurs during collection' do
      before do
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error when an exception occurs' do
        error = StandardError.new('Test error')
        allow(flexifield).to receive(:changed?).and_raise(error)
        expect(client.send(:collect_model_changes_v2)).to be true
        expect(Rails.logger).to have_received(:error).with(/Account: #{Account.current.id} Exception occurred while collecting model changes for central: Test error/)
      end

      it 'does not log when exception is not present' do
        error = StandardError.new
        allow(error).to receive(:present?).and_return(false)
        allow(flexifield).to receive(:changed?).and_raise(error)
        expect(client.send(:collect_model_changes_v2)).to be true
        expect(Rails.logger).not_to have_received(:error)
      end

      it 'does not log when exception is nil' do
        allow(flexifield).to receive(:changed?) do
          e = nil
          raise e if e.present?
          false
        end
        expect(client.send(:collect_model_changes_v2)).to be true
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when text fields have changed' do
      let(:text_blob_changes) do
        [
          { 'cf_test' => 'old' },
          { 'cf_test' => 'new' }
        ]
      end

      before do
        allow(flexifield).to receive(:changed?).and_return(false)
        allow(flexifield).to receive(:changes).and_return({})
        allow(flexifield_1).to receive(:changed?).and_return(true)
      end

      it 'handles hash previous blob' do
        allow(flexifield_1).to receive(:changes).and_return({ blob: text_blob_changes })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        expect(changes.first).to include(
                                   value: %w[old new]
                                 )
      end

      it 'handles JSON string previous blob' do
        json_blob_changes = [
          '{"cf_test":"old"}',
          { 'cf_test' => 'new' }
        ]
        allow(flexifield_1).to receive(:changes).and_return({ blob: json_blob_changes })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        expect(changes.first).to include(
                                   value: %w[old new]
                                 )
      end

      it 'skips unchanged values' do
        unchanged_blob = [
          { 'cf_test' => 'same' },
          { 'cf_test' => 'same' }
        ]
        allow(flexifield_1).to receive(:changes).and_return({ blob: unchanged_blob })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        expect(changes).to be_empty
      end
    end

    context 'when handling dropdown fields' do

      before do
        allow(flexifield).to receive(:changed?).and_return(true)
        allow(flexifield_1).to receive(:changed?).and_return(false)
      end

      it 'collects changes for dropdown fields' do
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        expect(changes.last).to include(
                                  name: 'cf_dropdown',
                                  type: 'dropdown',
                                  value: ['Option 1', 'Option 2']
                                )
      end
    end

    context 'when an error occurs during collection' do
      before do
        allow(flexifield).to receive(:changed?).and_raise(StandardError.new('Test error'))
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error when backtrace is present' do
        error = StandardError.new('Test error')
        allow(error).to receive(:backtrace).and_return(%w[line1 line2])
        allow(flexifield).to receive(:changed?).and_raise(error)
        expect(client.send(:collect_model_changes_v2)).to be true
        expect(Rails.logger).to have_received(:error).with("Account: #{Account.current.id} Exception occurred while collecting model changes for central: Test error")
      end

      it 'logs the error when backtrace is nil' do
        error = StandardError.new('Test error')
        allow(error).to receive(:backtrace).and_return(nil)
        allow(flexifield).to receive(:changed?).and_raise(error)
        expect(client.send(:collect_model_changes_v2)).to be true
        expect(Rails.logger).to have_received(:error).with("Account: #{Account.current.id} Exception occurred while collecting model changes for central: Test error")
      end

      it 'handles nil exception' do
        allow(Rails.logger).to receive(:error)
        # Simulate a nil exception scenario
        allow(flexifield).to receive(:changed?) do
          e = nil
          raise e if e.present?
          false
        end
        expect(client.send(:collect_model_changes_v2)).to be true
        expect(Rails.logger).not_to have_received(:error)
      end
    end

    context 'when text fields have changed' do
      let(:text_blob_changes) do
        [
          { 'cf_test' => 'old' }.to_json,
          { 'cf_test' => 'new' }
        ]
      end

      before do
        allow(flexifield).to receive(:changed?).and_return(false)
        allow(flexifield).to receive(:changes).and_return({})
        allow(flexifield_1).to receive(:changed?).and_return(true)
        allow(flexifield_1).to receive(:changes).and_return({
                                                              blob: text_blob_changes
                                                            })
      end

      it 'collects changes for text fields' do
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        expect(changes.first).to include(
                                   value: %w[old new]
                                 )
      end
    end

    context 'when handling dropdown fields' do
      let(:dropdown_field) do
        instance_double('WorkspaceFormField',
                        name: 'cf_dropdown',
                        column_name: 'cf_dropdown',
                        label: 'Dropdown Field',
                        field_type: :custom_dropdown,
                        choices: [
                          double('Choice', id: 1, value: 'Option 1'),
                          double('Choice', id: 2, value: 'Option 2')
                        ],
                        date_only?: false
        )
      end

      before do
        allow(flexifield).to receive(:changed?).and_return(true)
        allow(flexifield_1).to receive(:changed?).and_return(false)
      end

      it 'handles dropdown field with existing choices' do
        allow(flexifield).to receive(:changes).and_return({ 'cf_dropdown' => [1, 2] })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        changes_custom_dropdown_fields = client.instance_variable_get(:@central_changes)[:custom_dropdown_fields]
        expect(changes.first).to include(
                                   value: ['Option 1', 'Option 2']
                                 )
        expect(changes_custom_dropdown_fields.first).to include(
                                   value: ['Option 1', 'Option 2']
                                 )
      end

      it 'handles dropdown field with non-existent choice ids' do
        allow(flexifield).to receive(:changes).and_return({ 'cf_dropdown' => [3, 4] })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        changes_custom_dropdown_fields = client.instance_variable_get(:@central_changes)[:custom_dropdown_fields]
        expect(changes.first).to include(
                                   value: [nil, nil]
                                 )
        expect(changes_custom_dropdown_fields.first).to include(
                                   value: [nil, nil]
                                 )
      end

      it 'handles dropdown field with mix of existent and non-existent choice ids' do
        allow(flexifield).to receive(:changes).and_return({ 'cf_dropdown' => [1, 3] })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        changes_custom_dropdown_fields = client.instance_variable_get(:@central_changes)[:custom_dropdown_fields]
        expect(changes.first).to include(
                                   value: ['Option 1', nil]
                                 )
        expect(changes_custom_dropdown_fields.first).to include(
                                   value: ['Option 1', nil]
                                 )
      end
    end

    context 'when handling dropdown fields with safe navigation' do
      let(:dropdown_field) do
        instance_double('WorkspaceFormField',
                        name: 'cf_dropdown',
                        column_name: 'cf_dropdown',
                        label: 'Dropdown Field',
                        field_type: :custom_dropdown,
                        choices: [
                          double('Choice', id: 1, value: 'Option 1'),
                          double('Choice', id: nil, value: nil),
                          double('Choice', id: 2, value: 'Option 2')
                        ],
                        date_only?: false
        )
      end

      before do
        allow(custom_form).to receive(:custom_fields).and_return([dropdown_field])
        allow(flexifield).to receive(:changed?).and_return(true)
        allow(flexifield_1).to receive(:changed?).and_return(false)
      end

      it 'safely handles nil choice ids' do
        allow(flexifield).to receive(:changes).and_return({ 'cf_dropdown' => [1, 2] })
        client.send(:collect_model_changes_v2)
        changes = client.instance_variable_get(:@central_changes)[:custom_fields]
        changes_custom_dropdown_fields = client.instance_variable_get(:@central_changes)[:custom_dropdown_fields]
        expect(changes.first).to include(
                                   value: ['Option 1', 'Option 2']
                                 )
        expect(changes_custom_dropdown_fields.first).to include(
                                   value: ['Option 1', 'Option 2']
                                 )
      end
    end
  end

  describe '#logout_user_session' do
    let(:client) { described_class.new(id: 1, state: Client::ACTIVE_STATE) }

    context 'when removed_helpdesk_permissible_domains is present' do
      before do
        allow(client).to receive(:removed_helpdesk_permissible_domains).and_return(['example.com'])
      end

      it 'enqueues LogoutUsersWorker with email_domains_updated event' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          LogoutUsersWorker,
          { workspace_id: 1, event_type: Client::EVENT_TYPE[:email_domains_updated] }
        )
        client.logout_user_session
      end
    end

    context 'when state is not ACTIVE_STATE' do
      before do
        client.state = Client::ARCHIVED_STATE
        allow(client).to receive(:removed_helpdesk_permissible_domains).and_return(nil)
      end

      it 'enqueues LogoutUsersWorker with client_deactived event' do
        expect(SidekiqWorker).to receive(:enqueue).with(
          LogoutUsersWorker,
          { workspace_id: 1, event_type: Client::EVENT_TYPE[:client_deactivated] }
        )
        client.logout_user_session
      end
    end

    context 'when removed_helpdesk_permissible_domains is nil and state is ACTIVE_STATE' do
      before do
        allow(client).to receive(:removed_helpdesk_permissible_domains).and_return(nil)
      end

      it 'does not enqueue LogoutUsersWorker' do
        expect(SidekiqWorker).not_to receive(:enqueue)
        client.logout_user_session
      end
    end
  end

  describe '#unmap_workspace_from_old_portal' do
    let(:client) { described_class.new(id: 1, state: Client::ACTIVE_STATE) }
    let(:portal_setting) { instance_double('WorkspaceSharedSetting', setting_id: 2) }
    let(:old_portal) { instance_double('Portal', id: 2) }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive_message_chain(:portals, :find_by).and_return(old_portal)
      allow(client).to receive(:portal_setting).and_return(portal_setting)
      allow(old_portal).to receive(:unmap_product_workspace_ids=)
      allow(old_portal).to receive(:freshid_phase3_check?).and_return(false)
      allow(old_portal).to receive(:update_freshid_check?).and_return(false)
      allow(old_portal).to receive(:freshid_portal_api)
    end

    it 'unmaps the workspace from the old portal' do
      expect(old_portal).to receive(:unmap_product_workspace_ids=).with([client.id])
      client.send(:unmap_workspace_from_old_portal)
    end

    context 'when freshid_phase3_check? and update_freshid_check? are true' do
      before do
        allow(old_portal).to receive(:freshid_phase3_check?).and_return(true)
        allow(old_portal).to receive(:update_freshid_check?).and_return(true)
      end

      it 'calls freshid_portal_api with "update"' do
        expect(old_portal).to receive(:freshid_portal_api).with('update')
        client.send(:unmap_workspace_from_old_portal)
      end
    end

    context 'when freshid_phase3_check? or update_freshid_check? is false' do
      it 'does not call freshid_portal_api' do
        expect(old_portal).not_to receive(:freshid_portal_api)
        client.send(:unmap_workspace_from_old_portal)
      end
    end
  end

  describe '#custom_field_hash_v2' do
    let(:client) { described_class.new }
    let(:custom_form) { instance_double('WorkspaceForm') }
    let(:custom_field) do
      instance_double('WorkspaceFormField',
                      name: 'cf_test',
                      column_name: 'cf_test',
                      label: 'Test Field',
                      field_type: :custom_text,
                      date_only?: false
      )
    end

    before do
      allow(client).to receive(:custom_form).and_return(custom_form)
      allow(custom_form).to receive(:custom_fields).and_return([custom_field])
      allow(client).to receive(:custom_field).and_return({ 'cf_test' => 'test value' })
    end

    it 'returns formatted custom field data' do
      result = client.custom_field_hash_v2
      expect(result.first).to include(
                                name: 'cf_test',
                                column: 'cf_test',
                                label: 'Test Field',
                                value: 'test value',
                                type: 'text',
                                api_name: 'test'
                              )
    end

    context 'when field is date type' do
      let(:date_field) do
        instance_double('WorkspaceFormField',
                        name: 'cf_date',
                        column_name: 'cf_date',
                        label: 'Date Field',
                        field_type: :custom_date,
                        date_only?: true
        )
      end

      context 'when date value is present' do
        let(:date_value) { Date.new(2025, 4, 14) }

        before do
          allow(custom_form).to receive(:custom_fields).and_return([date_field])
          allow(client).to receive(:custom_field).and_return({ 'cf_date' => date_value })
        end

        it 'converts date value correctly' do
          result = client.custom_field_hash_v2
          expect(result.first).to include(
                                    value: date_value.to_date
                                  )
        end
      end

      context 'when date value is nil' do
        before do
          allow(custom_form).to receive(:custom_fields).and_return([date_field])
          allow(client).to receive(:custom_field).and_return({ 'cf_date' => nil })
        end

        it 'handles nil date value' do
          result = client.custom_field_hash_v2
          expect(result.first).to include(
                                    value: nil
                                  )
        end
      end
    end
  end

  describe '#custom_field_name_to_field' do
    let(:client) { described_class.new }
    let(:custom_form) { instance_double('WorkspaceForm') }
    let(:field1) { instance_double('WorkspaceFormField', column_name: 'cf_field1', name: 'cf_field1') }
    let(:field2) { instance_double('WorkspaceFormField', column_name: 'cf_field2', name: 'cf_field2') }
    let(:custom_fields) { [field1, field2] }

    before do
      allow(client).to receive(:custom_form).and_return(custom_form)
      allow(custom_form).to receive(:custom_fields).and_return(custom_fields)
    end

    it 'indexes custom fields by column name' do
      result = client.custom_field_name_to_field
      expect(result).to eq({
                             'cf_field1' => field1,
                             'cf_field2' => field2
                           })
    end

    it 'caches the result' do
      client.custom_field_name_to_field
      allow(custom_form).to receive(:custom_fields).and_return([]) # Should not be called again
      expect(client.custom_field_name_to_field).to eq({
                                                        'cf_field1' => field1,
                                                        'cf_field2' => field2
                                                      })
    end
  end

  describe '#class_name_for_central' do
    let(:client) { described_class.new }

    it 'returns the superclass name' do
      expect(client.class_name_for_central).to eq('Workspace')
    end
  end

  describe '#map_workspace_to_portal' do
    let(:client) { described_class.new(id: 1) }
    let(:portal) { instance_double('Portal', id: 2) }

    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(@account).to receive_message_chain(:portals, :find_by).and_return(portal)
      allow(client).to receive(:portal_setting).and_return(instance_double('WorkspaceSharedSetting', setting_id: portal.id))
      allow(portal).to receive(:map_product_workspace_ids=)
      allow(portal).to receive(:freshid_phase3_check?).and_return(false)
      allow(portal).to receive(:update_freshid_check?).and_return(false)
      allow(portal).to receive(:freshid_portal_api)
    end

    it 'maps the workspace to the portal' do
      expect(portal).to receive(:map_product_workspace_ids=).with([client.id])
      client.send(:map_workspace_to_portal)
    end

    context 'when freshid_phase3_check? and update_freshid_check? are true' do
      before do
        allow(portal).to receive(:freshid_phase3_check?).and_return(true)
        allow(portal).to receive(:update_freshid_check?).and_return(true)
      end

      it 'calls freshid_portal_api with "update"' do
        expect(portal).to receive(:freshid_portal_api).with('update')
        client.send(:map_workspace_to_portal)
      end
    end

    context 'when freshid_phase3_check? or update_freshid_check? is false' do
      it 'does not call freshid_portal_api' do
        expect(portal).not_to receive(:freshid_portal_api)
        client.send(:map_workspace_to_portal)
      end
    end
  end

  describe '#custom_dropdown_fields' do
    let(:client) { described_class.new }
    let(:custom_form) { instance_double('WorkspaceForm') }
    let(:custom_field) do
      instance_double('WorkspaceFormField',
                      name: 'cf_gender',
                      column_name: 'cf_number01',
                      label: 'Test Field',
                      field_type: :custom_dropdown,
                      choices: [
                        double('Choice', id: 1, value: 'Male'),
                        double('Choice', id: 2, value: 'Female')
                      ],
      )
    end

    let(:text_field) do
      instance_double('WorkspaceFormField',
        name: 'cf_text',
        column_name: 'cf_text01',
        field_type: :custom_text
      )
    end

    before do
      allow(client).to receive(:custom_form).and_return(custom_form)
      allow(custom_form).to receive(:custom_fields).and_return([custom_field, text_field])
    end

    context 'custom dropdown fields' do
      it 'custom dropdown fields are create with column and value' do
        allow(client).to receive(:custom_field).and_return({ 'cf_gender' => '1' })
        result = client.custom_dropdown_fields
        expect(result.first).to include(
                                  column: 'cf_dropdown01',
                                  value: 'Male'
                                )
      end

      it 'custom dropdown fields are created with column and value as nil when invalid choice is passed ' do
        allow(client).to receive(:custom_field).and_return({ 'cf_gender' => '3' })
        result = client.custom_dropdown_fields
        expect(result.first).to include(
                                  column: 'cf_dropdown01',
                                  value: nil
                                )
      end
    end
  end

  describe '#validate_archival_conditions', account_mode: :msp do
    before do
      User.first.make_current
    end

    context 'when the client is a default or MSP client' do
      it 'adds an error and aborts the update' do
        client1 = account.clients.find_by(display_id: 3)
        client1.state = Workspace::ARCHIVED_STATE
        client1.save
        expect(client1.errors[:state]).to include('Default and MSP Client cannot be deleted')
      end
    end

    context 'when the client is not inactive' do
      it 'adds an error and aborts the update' do
        client1 = create_client
        client1.state = Workspace::ARCHIVED_STATE
        client1.save
        expect(client1.errors[:state]).to include('Client must be in an deactivated state to be deleted')
      end
    end

    context 'when the client is valid for archival' do
      it 'does not add any errors or abort the update' do
        client1 = create_client(state: Workspace::WORKSPACE_STATE[:inactive])
        client1.state = Workspace::ARCHIVED_STATE
        client1.save
        expect(client1.errors[:base]).to be_empty
      end
    end

    context 'when the client is valid for archival' do
      let(:client) { create_client(state: Workspace::WORKSPACE_STATE[:inactive]) }
      let!(:expected_args) { { method: 'enque_job', id: client.id, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: @account.id, to_invoke: 'delete_workspace' }, scheduled_time: Client::CLIENT_RETENTION_PERIOD.from_now.iso8601 } }

      it 'enqueues the Kairos job' do
        allow(SidekiqWorker).to receive(:enqueue)
        client.enqueue_delete_job
        expect(SidekiqWorker).to have_received(:enqueue).with(Scheduler::KairosScheduler, expected_args).at_least(:once)
      end
    end
  end

  describe '#validate_deactivation', account_mode: :msp do
    let(:workspace_form) { @account.workspace_form }
    let(:workspace_strategy) { instance_double('ClientWorkspaceStrategy') }
    let(:location) { instance_double('Cmdb::Location') }
    let(:address) { instance_double('Address') }

    before do
      allow(account).to receive(:esm_cloud_type?).and_return(false)
      allow_any_instance_of(Client).to receive(:workspace_strategy).and_return(workspace_strategy)
      allow(workspace_strategy).to receive(:valid?).and_return(true)
      allow(workspace_strategy).to receive(:location).and_return(location)
      allow(location).to receive(:address).and_return(address)
      allow(location).to receive(:[]).with(anything).and_return('test_value')
      allow(workspace_strategy).to receive(:primary_contact).and_return({})
    end

    context 'on update' do
      context 'when client is default client' do
        let(:client) { @account.clients.find_by(display_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID) }

        context 'when state is not changed' do
          it 'does not add errors' do
            client.update(name: Faker::Lorem.word)
            expect(client.errors[:state]).to be_empty
          end
        end

        context 'when state is changed' do
          it 'adds errors when state is inactive' do
            client.update(state: Workspace::WORKSPACE_STATE[:inactive])
            expect(client.errors[:state]).to include('Cannot deactivate this client')
          end

          it 'add errors when state is changed to archived' do
            client.update(state: Workspace::WORKSPACE_STATE[:archived])
            expect(client.errors[:state]).to include('Default and MSP Client cannot be deleted')
          end
        end
      end

      context 'when client is MSP client' do
        let(:client) { @account.clients.find_by(display_id: Client::MSP_CLIENT_DISPLAY_ID) }

        context 'when state is not changed' do
          it 'does not add errors' do
            client.update(name: Faker::Lorem.word)
            expect(client.errors[:state]).to be_empty
          end
        end

        context 'when state is changed' do
          it 'adds errors when state is inactive' do
            client.update(state: Workspace::WORKSPACE_STATE[:inactive])
            expect(client.errors[:state]).to include('Cannot deactivate this client')
          end

          it 'add errors when state is changed to archived' do
            client.update(state: Workspace::WORKSPACE_STATE[:archived])
            expect(client.errors[:state]).to include('Default and MSP Client cannot be deleted')
          end
        end
      end

      context 'when client is not default or MSP client' do
        before do
          allow(Account).to receive(:current).and_return(@account)
          allow_any_instance_of(Client).to receive(:workspace_strategy).and_call_original
        end

        let(:user) { User.first }
        let(:client) do
          @account.clients.create!(
            name: Faker::Lorem.word,
            state: Workspace::WORKSPACE_STATE[:active],
            workspace_strategy_attributes: { strategy_type: ::WorkspaceStrategy.strategy_types[:client], meta_data: { primary_contact: { first_name: user.first_name, last_name: user.last_name || user.first_name, email: user.email } }, location_attributes: { name: I18n.t('itil.workspace.seed_data.location_name') }}
          )
        end

        context 'when state is not changed' do
          it 'does not add errors' do
            client.update(name: Faker::Lorem.word)
            expect(client.errors[:state]).to be_empty
          end
        end

        context 'when state is changed' do
          it 'add errors when state is archived' do
            client.update(state: Workspace::WORKSPACE_STATE[:archived])
            expect(client.errors[:state]).to include('Client must be in an deactivated state to be deleted')
          end

          it 'add errors when state is changed to archived' do
            client.update(state: Workspace::WORKSPACE_STATE[:inactive])
            expect(client.errors[:state]).to be_empty
          end
        end
      end
    end
  end

  def strategy_attributes
    first_name = User.current.first_name.to_s
    # last name is not mandatory in user table and dev seed data has it set to nil
    last_name = User.current.last_name || User.current.first_name
    email = User.current.email.to_s
    location = I18n.t('itil.workspace.seed_data.location_name')
    { strategy_type: ::WorkspaceStrategy.strategy_types[:client],
      meta_data: { primary_contact: { first_name: first_name, last_name: last_name, email: email } },
      location_attributes: { name: location } }
  end

  describe '#method_missing' do
    let(:client) { described_class.new }

    it 'returns :unhandled if method_str is not in DEFAULT_FIELD_MAPPING' do
      result = client.send(:handle_default_field, 'not_a_field', false, [])
      expect(result).to eq(:unhandled)
    end

    it 'raises NoMethodError if method is not handled by any handler' do
      expect { client.send(:method_missing, :not_a_field, []) }.to raise_error(NoMethodError)
    end

    it 'calls the mapped getter if method_str is in DEFAULT_FIELD_MAPPING and not a setter' do
      allow(client).to receive(:support_portal_id).and_return('portal-123')
      result = client.send(:method_missing, :portal, [])
      expect(result).to eq('portal-123')
    end

    it 'calls the mapped setter if method_str is in DEFAULT_FIELD_MAPPING and is a setter' do
      expect(client).to receive(:support_portal_id=).with(['portal-456'])
      client.send(:method_missing, :portal=, ['portal-456'])
    end
  end

  describe '#validate_single_portal_setting', account_mode: :msp do
    let(:account) { @account.make_current }
    let(:client) { create_client(account) }
    let(:portal1) { Portal.create!(name: 'Portal 1', account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com") }
    let(:portal2) { Portal.create!(name: 'Portal 2', account_id: account.id, portal_url: "#{Faker::Internet.domain_name}.com") }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when client has one portal setting' do
      before do
        WorkspaceSharedSetting.create!(
          account_id: account.id,
          workspace_id: client.display_id,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
          setting_id: portal1.id,
          created_by: 1
        )
      end

      it 'does not add validation error' do
        client.send(:validate_single_portal_setting)
        expect(client.errors[:base]).to be_empty
      end
    end

    context 'when client has no portal settings' do
      it 'does not add validation error' do
        client.send(:validate_single_portal_setting)
        expect(client.errors[:base]).to be_empty
      end
    end

    context 'when client has more than one portal setting' do
      before do
        WorkspaceSharedSetting.create!(
          account_id: account.id,
          workspace_id: client.display_id,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
          setting_id: portal1.id,
          created_by: 1
        )
        WorkspaceSharedSetting.create!(
          account_id: account.id,
          workspace_id: client.display_id,
          setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal],
          setting_id: portal2.id,
          created_by: 1
        )
      end

      it 'adds validation error' do
        client.send(:validate_single_portal_setting)
        expect(client.errors[:base]).to include('MSP clients can only have one portal setting')
      end
    end
  end
end
