# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::ProblemForm, type: :feature do
  let(:account) { double('Account', id: 1, features_included?: false) }
  let(:workspace) { double('Workspace', display_id: 5) }
  let(:config) { double('FormservModuleConfiguration') }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(account).to receive(:formserv_module_configuration_from_cache)
      .with('Itil::ProblemField')
      .and_return(config)
  end

  describe 'class hierarchy' do
    it 'inherits from Seeds::BaseFixture' do
      expect(described_class.superclass).to eq(Seeds::BaseFixture)
    end
  end

  describe '#initialize' do
    it 'defaults workspace_id to current_workspace.display_id' do
      seeder = described_class.new
      expect(seeder.workspace_id).to eq(5)
    end

    it 'accepts a custom workspace_id' do
      seeder = described_class.new(workspace_id: 99)
      expect(seeder.workspace_id).to eq(99)
    end
  end

  describe '#workspace_id' do
    it 'is accessible via attr_reader' do
      seeder = described_class.new(workspace_id: 10)
      expect(seeder).to respond_to(:workspace_id)
      expect(seeder.workspace_id).to eq(10)
    end
  end

  describe '#seed' do
    subject(:seeder) { described_class.new }

    it 'enqueues the seed worker via GlobalSidekiqWorker' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormSeedWorker,
        { current_account_id: 1, workspace_id: 5 }
      )
      seeder.seed
    end
  end

  describe '#workspace' do
    subject(:seeder) { described_class.new }

    it 'returns the current workspace' do
      expect(seeder.workspace).to eq(workspace)
    end
  end

  describe '#account' do
    subject(:seeder) { described_class.new }

    it 'returns the current account' do
      expect(seeder.account).to eq(account)
    end
  end

  describe '#seed_workspace_problem_form' do
    subject(:seeder) { described_class.new(workspace_id: 5) }

    it 'delegates to seed_problem_form' do
      expect(seeder).to receive(:seed_problem_form)
      seeder.seed_workspace_problem_form
    end
  end

  describe '#seed_problem_form (private)' do
    context 'when workspace_id is the global workspace display id' do
      subject(:seeder) { described_class.new(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      it 'returns early without seeding' do
        expect(seeder).not_to receive(:seed_local_workspace_form)
        seeder.send(:seed_problem_form)
      end
    end

    context 'when feature flag and write mode are enabled' do
      subject(:seeder) { described_class.new(workspace_id: 5) }

      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        allow(config).to receive(:write_mode_formserv?).and_return(true)
      end

      it 'calls seed_local_workspace_form' do
        expect(seeder).to receive(:seed_local_workspace_form)
        seeder.send(:seed_problem_form)
      end
    end

    context 'when itsm_problem_formserv_migration? is false' do
      subject(:seeder) { described_class.new(workspace_id: 5) }

      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(false)
      end

      it 'does not seed' do
        expect(seeder).not_to receive(:seed_local_workspace_form)
        seeder.send(:seed_problem_form)
      end
    end

    context 'when write_to_formserv? is false' do
      subject(:seeder) { described_class.new(workspace_id: 5) }

      before do
        allow(account).to receive(:itsm_problem_formserv_migration?).and_return(true)
        allow(config).to receive(:write_mode_formserv?).and_return(false)
      end

      it 'does not seed' do
        expect(seeder).not_to receive(:seed_local_workspace_form)
        seeder.send(:seed_problem_form)
      end
    end
  end

  describe '#write_to_formserv? (private)' do
    subject(:seeder) { described_class.new }

    context 'when config write_mode_formserv? is true' do
      before { allow(config).to receive(:write_mode_formserv?).and_return(true) }

      it 'returns true' do
        expect(seeder.send(:write_to_formserv?)).to eq(true)
      end
    end

    context 'when config write_mode_formserv? is false' do
      before { allow(config).to receive(:write_mode_formserv?).and_return(false) }

      it 'returns false' do
        expect(seeder.send(:write_to_formserv?)).to eq(false)
      end
    end

    context 'when config is nil' do
      before do
        allow(account).to receive(:formserv_module_configuration_from_cache)
          .with('Itil::ProblemField')
          .and_return(nil)
      end

      it 'returns false' do
        expect(seeder.send(:write_to_formserv?)).to eq(false)
      end
    end
  end

  describe '#seed_local_workspace_form (private)' do
    subject(:seeder) { described_class.new(workspace_id: 5) }

    let(:global_form) { double('GlobalProblemForm', service_form_id: 100) }
    let(:field1) do
      double('Field',
             id: 10, label: 'Status', name: 'status', placeholder: '',
             type: 'dropdown', position: 1, required: true, deleted: false,
             default: true, custom: false, column_name: nil,
             choices: [], field_options: { 'description' => 'Status' })
    end
    let(:field2) do
      double('Field',
             id: 20, label: 'Priority', name: 'priority', placeholder: '',
             type: 'dropdown', position: 2, required: true, deleted: true,
             default: true, custom: false, column_name: 'priority_col',
             choices: [], field_options: {})
    end
    let(:form) { double('Form', id: 42, service_form_id: 'fs-ws-456') }
    let(:form_access_service) { double('FormAccessService') }

    let(:workspaces_cache) { { 5 => workspace } }

    before do
      allow(account).to receive(:global_problem_form).and_return(global_form)
      allow(global_form).to receive(:fields).and_return([field1, field2])
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return(workspaces_cache)
      allow(::FormService::FormAccess::FormAccessService).to receive(:new).and_return(form_access_service)
      allow(form_access_service).to receive(:create_form).and_return(form)
      allow(GlobalSidekiqWorker).to receive(:enqueue)
    end

    it 'filters out deleted global fields' do
      seeder.send(:seed_local_workspace_form)
      expect(form_access_service).to have_received(:create_form) do |_ws, fields_hash|
        expect(fields_hash.length).to eq(1)
        expect(fields_hash.first[:name]).to eq('status')
      end
    end

    it 'creates a form via FormAccessService with the workspace' do
      expect(form_access_service).to receive(:create_form).with(workspace, anything)
      seeder.send(:seed_local_workspace_form)
    end

    it 'uses WorkspaceProblemFormContext' do
      expect(Itil::WorkspaceProblemFormContext).to receive(:new).and_call_original
      seeder.send(:seed_local_workspace_form)
    end

    it 'logs success' do
      allow(Rails.logger).to receive(:info)
      seeder.send(:seed_local_workspace_form)
      expect(Rails.logger).to have_received(:info).with(/Seeded local workspace problem form for workspace: 5/)
    end

    it 'enqueues the reconciliation worker after form creation' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(
        Problem::FormservWriteReconciliationWorker,
        hash_including(
          current_account_id: 1,
          use_case: "seed",
          form_scope: "workspace",
          service_form_id: 'fs-ws-456',
          workspace_id: 5
        )
      )
      seeder.send(:seed_local_workspace_form)
    end

    context 'when reconciliation enqueue fails' do
      before do
        allow(GlobalSidekiqWorker).to receive(:enqueue)
          .with(Problem::FormservWriteReconciliationWorker, anything)
          .and_raise(StandardError, 'redis down')
      end

      it 'logs the error and does not raise' do
        expect(Rails.logger).to receive(:error).with(/Failed to enqueue workspace seed reconciliation/)
        expect { seeder.send(:seed_local_workspace_form) }.not_to raise_error
      end
    end
  end

  describe '#build_field_hash (private)' do
    subject(:seeder) { described_class.new(workspace_id: 5) }

    let(:global_form) { double('GlobalProblemForm', service_form_id: 100) }
    let(:global_field) do
      double('Field',
             id: 10, label: 'Status', name: 'status', placeholder: '',
             type: 'dropdown', position: 1, required: true,
             default: true, custom: false, column_name: nil,
             choices: [], field_options: { 'description' => 'Status' })
    end

    it 'returns a hash with the expected keys' do
      result = seeder.send(:build_field_hash, global_field, global_form)
      expect(result).to include(
        id: 10, label: 'Status', name: 'status', type: 'dropdown',
        position: 1, required: true, deleted: false, default: true,
        derived: true, custom: false
      )
    end

    it 'includes a reference to the global form and field' do
      result = seeder.send(:build_field_hash, global_field, global_form)
      expect(result[:reference]).to eq(form_id: 100, field_id: 10)
    end

    it 'merges reference into field_options' do
      result = seeder.send(:build_field_hash, global_field, global_form)
      expect(result[:field_options]['reference']).to be_present
      parsed = JSON.parse(result[:field_options]['reference'])
      expect(parsed['form_id']).to eq(100)
      expect(parsed['field_id']).to eq(10)
    end

    context 'when column_name is present' do
      before { allow(global_field).to receive(:column_name).and_return('status_col') }

      it 'includes column_name in the hash' do
        result = seeder.send(:build_field_hash, global_field, global_form)
        expect(result[:column_name]).to eq('status_col')
      end
    end

    context 'when column_name is nil' do
      it 'does not include column_name' do
        result = seeder.send(:build_field_hash, global_field, global_form)
        expect(result).not_to have_key(:column_name)
      end
    end

    context 'when field_options is a JSON string' do
      before do
        allow(global_field).to receive(:field_options).and_return('{"description":"Status"}')
      end

      it 'parses the string into a hash' do
        result = seeder.send(:build_field_hash, global_field, global_form)
        expect(result[:field_options]).to be_a(Hash)
        expect(result[:field_options]['description']).to eq('Status')
      end
    end

    context 'when field_options is an invalid JSON string' do
      before do
        allow(global_field).to receive(:field_options).and_return('not valid json')
      end

      it 'falls back to an empty hash with reference' do
        result = seeder.send(:build_field_hash, global_field, global_form)
        expect(result[:field_options]).to be_a(Hash)
        expect(result[:field_options]['reference']).to be_present
      end
    end

    context 'when field_options is nil' do
      before { allow(global_field).to receive(:field_options).and_return(nil) }

      it 'uses an empty hash with reference' do
        result = seeder.send(:build_field_hash, global_field, global_form)
        expect(result[:field_options]).to be_a(Hash)
        expect(result[:field_options]['reference']).to be_present
      end
    end
  end

  describe '#build_choices_array (private)' do
    subject(:seeder) { described_class.new(workspace_id: 5) }

    let(:choice) do
      double('Choice').tap do |c|
        allow(c).to receive(:safe_send).with('id').and_return(1)
        allow(c).to receive(:safe_send).with('type').and_return('status')
        allow(c).to receive(:safe_send).with('internal_name').and_return('open')
        allow(c).to receive(:safe_send).with('value').and_return('Open')
        allow(c).to receive(:safe_send).with('position').and_return(1)
        allow(c).to receive(:safe_send).with('editable').and_return(true)
        allow(c).to receive(:safe_send).with('custom').and_return(false)
        allow(c).to receive(:safe_send).with('dependent_ids').and_return({})
        allow(c).to receive(:safe_send).with('choice_options').and_return({ sla_timer: :on })
        allow(c).to receive(:safe_send).with('field_id').and_return(10)
      end
    end

    let(:global_field) { double('Field', choices: [choice]) }

    it 'maps each choice to a hash with the expected keys' do
      result = seeder.send(:build_choices_array, global_field)
      expect(result.length).to eq(1)
      expect(result.first).to include(
        id: 1, type: 'status', internal_name: 'open', value: 'Open',
        position: 1, editable: true, custom: false, field_id: 10
      )
    end

    it 'includes dependent_ids and choice_options' do
      result = seeder.send(:build_choices_array, global_field)
      expect(result.first[:dependent_ids]).to eq({})
      expect(result.first[:choice_options]).to eq(sla_timer: :on)
    end

    context 'when dependent_ids is nil' do
      before { allow(choice).to receive(:safe_send).with('dependent_ids').and_return(nil) }

      it 'defaults to empty hash' do
        result = seeder.send(:build_choices_array, global_field)
        expect(result.first[:dependent_ids]).to eq({})
      end
    end

    context 'when choice_options is nil' do
      before { allow(choice).to receive(:safe_send).with('choice_options').and_return(nil) }

      it 'defaults to empty hash' do
        result = seeder.send(:build_choices_array, global_field)
        expect(result.first[:choice_options]).to eq({})
      end
    end

    context 'with nil values compacted' do
      before do
        allow(choice).to receive(:safe_send).with('type').and_return(nil)
        allow(choice).to receive(:safe_send).with('internal_name').and_return(nil)
      end

      it 'removes nil keys via compact' do
        result = seeder.send(:build_choices_array, global_field)
        expect(result.first).not_to have_key(:type)
        expect(result.first).not_to have_key(:internal_name)
      end
    end
  end
end
