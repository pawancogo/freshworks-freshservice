# frozen_string_literal: true
require 'spec_helper'

describe Marketplace::SeedCustomFormFields, type: :helper do
  before do
    @account.make_current
    (Account.current.global_workspace_from_cache || Workspace.primary_workspace).make_current
  end

  let(:label) { 'Risk Assessment Questions And Answer' }
  let(:workspace_id) { Workspace.current.display_id }

  let(:field_hash) do
    {
      workspace_id: workspace_id,
      label: label,
      field_type: 'custom_paragraph',
      required: false,
      required_for_closure: false,
      field_options: { 'meta' => {} }
    }
  end

  it 'creates a change custom field via service' do
    expect do
      Marketplace::SeedCustomFormFields.create_change_fields([field_hash])
    end.to change { Itil::CustomFormField.where(type: 'Itil::ChangeField').count }.by(1)

    field = Itil::CustomFormField.where(type: 'Itil::ChangeField', label: label).last
    expect(field.name).to include('risk_assessment_questions_and_answer')
    expect(field).not_to be_nil
    expect(field.field_type).to eq('custom_paragraph')
    expect(field.workspace_id).to eq(workspace_id)
  end

  it 'creates another field with same label but unique name when one exists already' do
    # Pre-create field to simulate existing one
    existing = Itil::ChangeFieldService.new(field_hash).create_field

    expect do
      Marketplace::SeedCustomFormFields.create_change_fields([field_hash])
    end.to change { Itil::CustomFormField.where(type: 'Itil::ChangeField', label: label).count }.by(1)

    latest = Itil::CustomFormField.where(type: 'Itil::ChangeField', label: label).order(:id).last
    expect(latest).not_to be_nil
    expect(existing.name).not_to eq(latest.name)
  end

  it 'logs unknown error to stdout and continues processing' do
    allow_any_instance_of(Itil::ChangeFieldService).to receive(:create_field)
      .and_raise(StandardError.new('boom'))

    expect(Rails.logger).to receive(:error).with(/Error creating field: StandardError - boom/)

    expect do
      Marketplace::SeedCustomFormFields.create_change_fields([field_hash])
    end.not_to raise_error
  end
end

describe MarketplaceAppSeeding::RiskAssessmentWorker, type: :worker do
  before do
    @account.make_current
    (Account.current.global_workspace_from_cache || Workspace.primary_workspace).make_current
  end

  let(:worker) { MarketplaceAppSeeding::RiskAssessmentWorker.new }
  let(:primary_workspace) { Workspace.primary_workspace }
  let(:global_workspace) { Account.current.global_workspace_from_cache }

  describe 'workspace selection logic' do
    context 'when in single workspace mode' do
      before do
        allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
        allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace)
        allow(primary_workspace).to receive(:display_id).and_return(2)
      end

      it 'selects primary workspace for field creation' do
        expect(Account.current.workspaces).to receive(:find_by).with(display_id: 2).and_return(primary_workspace)
        expect(primary_workspace).to receive(:make_current)

        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return([])

        Sidekiq::Testing.inline! { worker.perform({}) }
      end

      it 'creates field with correct workspace_id from primary workspace' do
        allow(Account.current.workspaces).to receive(:find_by).and_return(primary_workspace)
        allow(primary_workspace).to receive(:make_current)

        expect(Marketplace::SeedCustomFormFields).to receive(:create_change_fields) do |fields|
          expect(fields.first[:workspace_id]).to eq(2)
        end.and_return([{ name: 'test_field' }])

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when in multi workspace mode' do
      before do
        allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(false)
        allow(Account.current).to receive(:global_workspace_from_cache).and_return(global_workspace)
        allow(global_workspace).to receive(:display_id).and_return(1)
      end

      it 'selects global workspace for field creation' do
        expect(Account.current.workspaces).to receive(:find_by).with(display_id: 1).and_return(global_workspace)
        expect(global_workspace).to receive(:make_current)

        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return([])

        Sidekiq::Testing.inline! { worker.perform({}) }
      end

      it 'creates field with correct workspace_id from global workspace' do
        allow(Account.current.workspaces).to receive(:find_by).and_return(global_workspace)
        allow(global_workspace).to receive(:make_current)

        expect(Marketplace::SeedCustomFormFields).to receive(:create_change_fields) do |fields|
          expect(fields.first[:workspace_id]).to eq(1)
        end.and_return([{ name: 'test_field' }])

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when workspace selection fails' do
      it 'raises an error when no workspace is found' do
        allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
        allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace)
        allow(primary_workspace).to receive(:display_id).and_return(2)
        allow(Account.current.workspaces).to receive(:find_by).with(display_id: 2).and_return(nil)

        expect do
          Sidekiq::Testing.inline! { worker.perform({}) }
        end.to raise_error(NoMethodError, /undefined method 'make_current' for nil/)
      end
    end

    context 'when primary workspace is not found' do
      it 'raises an error when primary workspace is nil' do
        allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
        allow(Workspace).to receive(:primary_workspace).and_return(nil)

        expect do
          Sidekiq::Testing.inline! { worker.perform({}) }
        end.to raise_error(NoMethodError, /undefined method 'display_id' for nil/)
      end
    end
  end

  describe 'label validation' do
    let(:mock_field) { double('field', label: 'Risk Assessment Questions And Answer') }
    let(:field_data) { [{ name: 'test_field' }] }

    before do
      allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
      allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace)
      allow(primary_workspace).to receive(:display_id).and_return(2)
      allow(Account.current.workspaces).to receive(:find_by).and_return(primary_workspace)
      allow(primary_workspace).to receive(:make_current)
      allow(Itil::ChangeField).to receive(:workspace_fields).and_return(double(count: 5))
    end

    context 'when field label does not exist' do
      it 'creates the field successfully' do
        allow(Account.current).to receive(:all_change_fields_from_cache).and_return([])
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(field_data)
        allow(Itil::ChangeField).to receive(:find_by).and_return(nil)

        expect(Marketplace::SeedCustomFormFields).to receive(:create_change_fields)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when field label already exists' do
      it 'raises DuplicateFieldLabelError and logs warning' do
        allow(Account.current).to receive(:all_change_fields_from_cache).and_return([mock_field])

        expect(Rails.logger).to receive(:warn).with(/Risk Assessment field already exists: Field label 'Risk Assessment Questions And Answer' already exists, skipping creation/)

        expect do
          Sidekiq::Testing.inline! { worker.perform({}) }
        end.not_to raise_error
      end

      it 'does not call Marketplace::SeedCustomFormFields when label exists' do
        allow(Account.current).to receive(:all_change_fields_from_cache).and_return([mock_field])

        expect(Marketplace::SeedCustomFormFields).not_to receive(:create_change_fields)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when cache returns multiple fields' do
      it 'checks all fields for label match' do
        other_field = double('field', label: 'Other Field')
        allow(Account.current).to receive(:all_change_fields_from_cache).and_return([other_field, mock_field])

        expect(Rails.logger).to receive(:warn).with(/Risk Assessment field already exists/)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end
  end

  describe 'workspace mapping creation' do
    let(:mock_field) { double('field', id: 123, name: 'test_field', position: 5, account_id: 1, ws_field_mappings: []) }
    let(:field_data) { [{ name: 'test_field' }] }

    before do
      allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
      allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace)
      allow(primary_workspace).to receive(:display_id).and_return(2)
      allow(Account.current.workspaces).to receive(:find_by).and_return(primary_workspace)
      allow(primary_workspace).to receive(:make_current)
      allow(Itil::ChangeField).to receive(:workspace_fields).and_return(double(count: 5))
      allow(Account.current).to receive(:all_change_fields_from_cache).and_return([])
    end

    context 'when field has no workspace mappings' do
      it 'creates workspace mapping for field' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)
        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger to avoid argument issues
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 2')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 2')

        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
  field_id: 123,
  workspace_id: 2,
  position: 5,
  account_id: 1
)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when field already has workspace mappings' do
      it 'skips creating workspace mapping' do
        # Mock the field mappings association to return a relation with existing mapping
        existing_relation = double('existing_relation')
        allow(existing_relation).to receive(:where).with(workspace_id: 2).and_return(existing_relation)
        allow(existing_relation).to receive(:exists?).and_return(true)
        allow(mock_field).to receive(:ws_field_mappings).and_return(existing_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)
        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        expect(Itil::CustomFormFieldWsMapping).not_to receive(:create!)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when field is not found' do
      it 'skips creating workspace mapping' do
        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: nil))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)
        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        expect(Itil::CustomFormFieldWsMapping).not_to receive(:create!)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when workspace is not global (local workspace)' do
      it 'calls create_mapping_for_workspace instead of create_mappings_for_all_workspaces' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock Workspace.find_by to return a local workspace (not global)
        local_workspace = double('workspace', display_id: 2, global_workspace?: false)
        allow(Workspace).to receive(:find_by).with(display_id: 2).and_return(local_workspace)

        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 2')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 2')

        # Expect create_mapping_for_workspace to be called (not create_mappings_for_all_workspaces)
        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
          field_id: 123,
          workspace_id: 2,
          position: 5,
          account_id: 1
        )

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when workspace is global (line 87 true branch)' do
      it 'calls create_mappings_for_all_workspaces when Workspace.find_by returns global workspace' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock Workspace.find_by to return a global workspace (TRUE branch of line 87)
        global_workspace = double('workspace', display_id: 2, global_workspace?: true)
        allow(Workspace).to receive(:find_by).with(display_id: 2).and_return(global_workspace)

        # Mock Account.current.workspaces_from_cache to return workspaces
        allow(Account.current).to receive(:workspaces_from_cache).and_return([global_workspace])

        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 2')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 2')

        # Expect create_mappings_for_all_workspaces to be called (TRUE branch of line 87)
        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
          field_id: 123,
          workspace_id: 2,
          position: 5,
          account_id: 1
        )

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end

    context 'when condition is false (various scenarios)' do
      it 'calls create_mapping_for_workspace when Workspace.find_by returns nil' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock Workspace.find_by to return nil (FALSE branch of line 87 - safe navigation operator)
        allow(Workspace).to receive(:find_by).with(display_id: 2).and_return(nil)

        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 2')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 2')

        # Expect create_mapping_for_workspace to be called (FALSE branch of line 87)
        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
          field_id: 123,
          workspace_id: 2,
          position: 5,
          account_id: 1
        )

        Sidekiq::Testing.inline! { worker.perform({}) }
      end

      it 'calls create_mapping_for_workspace when workspace is not global' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock Workspace.find_by to return a local workspace (FALSE branch of line 87 - global_workspace? returns false)
        local_workspace = double('workspace', display_id: 2, global_workspace?: false)
        allow(Workspace).to receive(:find_by).with(display_id: 2).and_return(local_workspace)

        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 2')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 2')

        # Expect create_mapping_for_workspace to be called (FALSE branch of line 87)
        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
          field_id: 123,
          workspace_id: 2,
          position: 5,
          account_id: 1
        )

        Sidekiq::Testing.inline! { worker.perform({}) }
      end

      it 'calls create_mapping_for_workspace when global_workspace? returns nil' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock Workspace.find_by to return a workspace with global_workspace? returning nil (FALSE branch of line 87 - edge case)
        edge_case_workspace = double('workspace', display_id: 2)
        allow(edge_case_workspace).to receive(:global_workspace?).and_return(nil)
        allow(Workspace).to receive(:find_by).with(display_id: 2).and_return(edge_case_workspace)

        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 2')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 2')

        # Expect create_mapping_for_workspace to be called (FALSE branch of line 87)
        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
          field_id: 123,
          workspace_id: 2,
          position: 5,
          account_id: 1
        )

        Sidekiq::Testing.inline! { worker.perform({}) }
      end

      it 'logs error and raises exception when Workspace.find_by raises exception' do
        # Mock the field mappings association to return an empty relation
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock Workspace.find_by to raise an exception (FALSE branch of line 87 - exception handling)
        allow(Workspace).to receive(:find_by).with(display_id: 2).and_raise(StandardError.new('Database error'))

        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        # Mock Rails.logger
        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        # Only expect the error log message, not the info messages since the method execution is interrupted
        expect(logger_double).to receive(:error).with('Unable to create risk assessment fields: StandardError - Database error')

        # Don't expect create_mapping_for_workspace to be called since the exception interrupts execution
        expect(Itil::CustomFormFieldWsMapping).not_to receive(:create!)

        # Expect the exception to be raised after logging
        expect do
          Sidekiq::Testing.inline! { worker.perform({}) }
        end.to raise_error(StandardError, 'Database error')
      end
    end
  end

  describe 'global workspace mapping creation' do
    let(:mock_field) { double('field', id: 123, name: 'test_field', position: 5, account_id: 1, ws_field_mappings: []) }
    let(:field_data) { [{ name: 'test_field', position: 5 }] }
    let(:local_workspace) { double('workspace', display_id: 3, global_workspace?: false) }

    before do
      allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(false)
      allow(Account.current).to receive(:global_workspace_from_cache).and_return(global_workspace)
      allow(global_workspace).to receive(:display_id).and_return(1)
      allow(Account.current.workspaces).to receive(:find_by).and_return(global_workspace)
      allow(global_workspace).to receive(:make_current)
      allow(Itil::ChangeField).to receive(:workspace_fields).and_return(double(count: 5))
      allow(Account.current).to receive(:all_change_fields_from_cache).and_return([])
      allow(Workspace).to receive(:find_by).with(display_id: 1).and_return(global_workspace)
      allow(global_workspace).to receive(:global_workspace?).and_return(true)
    end

    context 'when creating field in global workspace' do
      it 'creates mappings for all workspaces' do
        # Mock the field mappings association properly
        empty_relation = double('empty_relation')
        allow(empty_relation).to receive(:where).with(workspace_id: 1).and_return(empty_relation)
        allow(empty_relation).to receive(:where).with(workspace_id: 3).and_return(empty_relation)
        allow(empty_relation).to receive(:exists?).and_return(false)
        allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

        allow(Account.current).to receive(:workspaces_from_cache).and_return([global_workspace, local_workspace])

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(1).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 1, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        # Mock get_max_position_for_workspace
        allow(worker).to receive(:get_max_position_for_workspace).with(3).and_return(10)
        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 1')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 1')
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 3')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 3')

        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
  field_id: 123,
  workspace_id: 1,
  position: 5,
  account_id: 1
)
        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).with(
  field_id: 123,
  workspace_id: 3,
  position: 11,
  account_id: 1
)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end

      it 'skips workspaces that already have mappings' do
        # Mock the field mappings association properly
        mixed_relation = double('mixed_relation')
        allow(mixed_relation).to receive(:where).with(workspace_id: 1).and_return(double(exists?: true))
        allow(mixed_relation).to receive(:where).with(workspace_id: 3).and_return(double(exists?: false))
        allow(mock_field).to receive(:ws_field_mappings).and_return(mixed_relation)

        allow(Account.current).to receive(:workspaces_from_cache).and_return([global_workspace, local_workspace])

        # Mock the database queries that the worker will make
        allow(Itil::ChangeField).to receive(:workspace_fields).with(1).and_return(double(count: 5))
        allow(Itil::ChangeField).to receive(:where).with(workspace_id: 1, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))
        allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)

        allow(worker).to receive(:get_max_position_for_workspace).with(3).and_return(10)
        # Mock cache clearing
        allow(Account.current).to receive(:clear_change_fields_from_cache)
        allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

        logger_double = double('logger')
        allow(Rails).to receive(:logger).and_return(logger_double)
        expect(logger_double).to receive(:info).with('Creating workspace mapping for field: test_field in workspace: 3')
        expect(logger_double).to receive(:info).with('Workspace mapping created for field test_field in workspace 3')

        expect(Itil::CustomFormFieldWsMapping).to receive(:create!).once.with(
  field_id: 123,
  workspace_id: 3,
  position: 11,
  account_id: 1
)

        Sidekiq::Testing.inline! { worker.perform({}) }
      end
    end
  end

  describe 'get_max_position_for_workspace' do
    it 'returns the maximum position for a workspace' do
      allow(Itil::CustomFormFieldWsMapping).to receive(:joins).and_return(double(where: double(maximum: 15)))

      result = worker.send(:get_max_position_for_workspace, 2)
      expect(result).to eq(15)
    end

    it 'returns 0 when no mappings exist' do
      allow(Itil::CustomFormFieldWsMapping).to receive(:joins).and_return(double(where: double(maximum: nil)))

      result = worker.send(:get_max_position_for_workspace, 2)
      expect(result).to eq(0)
    end
  end

  describe 'cache clearing' do
    before do
      allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
      allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace)
      allow(primary_workspace).to receive(:display_id).and_return(2)
      allow(Account.current.workspaces).to receive(:find_by).and_return(primary_workspace)
      allow(primary_workspace).to receive(:make_current)
      allow(Itil::ChangeField).to receive(:workspace_fields).and_return(double(count: 5))
      allow(Account.current).to receive(:all_change_fields_from_cache).and_return([])
      allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return([])
    end

    it 'clears change field caches' do
      expect(Account.current).to receive(:clear_change_fields_from_cache)
      expect(Cache::Memcache::Workspace).to receive(:clear_field_caches).with(
account_id: Account.current.id,
entity: 'Itil::ChangeField',
workspace_id: 2
      )

      Sidekiq::Testing.inline! { worker.perform({}) }
    end
  end

  describe 'error handling' do
    it 'handles exceptions gracefully from marketplace seeding' do
      allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_raise(StandardError.new('boom'))

      expect(Rails.logger).to receive(:error).with(/Unable to create risk assessment fields: StandardError - boom/)

      expect do
        Sidekiq::Testing.inline! { worker.perform({}) }
      end.to raise_error(StandardError, 'boom')
    end

    it 'handles exceptions from workspace mapping creation' do
      allow(Account.current.workspaces).to receive(:single_workspace_mode).and_return(true)
      allow(Workspace).to receive(:primary_workspace).and_return(primary_workspace)
      allow(primary_workspace).to receive(:display_id).and_return(2)
      allow(Account.current.workspaces).to receive(:find_by).and_return(primary_workspace)
      allow(primary_workspace).to receive(:make_current)
      allow(Itil::ChangeField).to receive(:workspace_fields).and_return(double(count: 5))
      allow(Account.current).to receive(:all_change_fields_from_cache).and_return([])

      mock_field = double('field', id: 123, name: 'test_field', position: 5, account_id: 1)

      # Mock the field mappings association properly
      empty_relation = double('empty_relation')
      allow(empty_relation).to receive(:where).with(workspace_id: 2).and_return(empty_relation)
      allow(empty_relation).to receive(:exists?).and_return(false)
      allow(mock_field).to receive(:ws_field_mappings).and_return(empty_relation)

      # Mock the database queries that the worker will make
      allow(Itil::ChangeField).to receive(:workspace_fields).with(2).and_return(double(count: 5))
      allow(Itil::ChangeField).to receive(:where).with(workspace_id: 2, label: 'Risk Assessment Questions And Answer').and_return(double(last: mock_field))

      allow(Marketplace::SeedCustomFormFields).to receive(:create_change_fields).and_return(nil)
      allow(Itil::CustomFormFieldWsMapping).to receive(:create!).and_raise(StandardError.new('mapping error'))

      # Mock cache clearing
      allow(Account.current).to receive(:clear_change_fields_from_cache)
      allow(Cache::Memcache::Workspace).to receive(:clear_field_caches)

      expect(Rails.logger).to receive(:error).with(/Unable to create risk assessment fields: StandardError - mapping error/)

      expect do
        Sidekiq::Testing.inline! { worker.perform({}) }
      end.to raise_error(StandardError, 'mapping error')
    end

    it 'handles DuplicateFieldLabelError gracefully' do
      allow(Account.current).to receive(:all_change_fields_from_cache).and_return([double('field', label: 'Risk Assessment Questions And Answer')])

      expect(Rails.logger).to receive(:warn).with(/Risk Assessment field already exists/)

      expect do
        Sidekiq::Testing.inline! { worker.perform({}) }
      end.not_to raise_error
    end
  end

  describe 'field creation validation' do
    it 'invokes marketplace seeding for risk_assessment without raising' do
      allow(Account.current).to receive(:all_change_fields_from_cache).and_return([])

      expect(Marketplace::SeedCustomFormFields).to receive(:create_change_fields) do |fields|
        expect(fields).to be_an(Array)
        expect(fields.size).to eq(1)
        attrs = fields.first
        expect(attrs[:label]).to eq('Risk Assessment Questions And Answer')
        expect(attrs[:field_type]).to eq('custom_paragraph')
        expect(attrs[:workspace_id]).to eq(Workspace.current.display_id)
        expect(attrs[:field_options]['meta']['helptext']).to eq('This field was created and used by the Risk Assessment Marketplace App. Deleting this will cause the app to fail')
      end.and_return([])

      Sidekiq::Testing.inline! { worker.perform({}) }
    end
  end

  describe 'DuplicateFieldLabelError' do
    it 'is defined as a custom error class' do
      expect(MarketplaceAppSeeding::RiskAssessmentWorker::DuplicateFieldLabelError).to be < StandardError
    end
  end
end
