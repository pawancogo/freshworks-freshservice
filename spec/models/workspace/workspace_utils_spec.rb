# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Workspace, type: :model do
  let(:workspace) { described_class.new(display_id: 42, name: 'Test Workspace') }
  let(:primary_email_config) { instance_double('EmailConfig') }

  describe '#default_friendly_email' do
    context 'when primary email configuration exists' do
      before do
        allow(workspace).to receive(:primary_email_config).and_return(primary_email_config)
      end

      it 'returns friendly_email from primary_email_config for workspace notifications' do
        allow(primary_email_config).to receive(:friendly_email).and_return('support@company.com')
        expect(primary_email_config).to receive(:friendly_email)
        expect(workspace.default_friendly_email).to eq('support@company.com')
      end
    end

    context 'when primary email configuration is missing' do
      before do
        allow(workspace).to receive(:primary_email_config).and_return(nil)
      end

      it 'raises NoMethodError when trying to access friendly_email on nil config' do
        expect { workspace.default_friendly_email }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#default_friendly_email_personalize' do
    let(:user_name) { 'John Doe' }

    before do
      allow(workspace).to receive(:primary_email_config).and_return(primary_email_config)
    end

    it 'returns personalized friendly email from primary email config' do
      allow(primary_email_config).to receive(:friendly_email_personalize).with(user_name).and_return('John Doe <support@company.com>')
      expect(workspace.default_friendly_email_personalize(user_name)).to eq('John Doe <support@company.com>')
    end

    it 'delegates to primary_email_config.friendly_email_personalize with user_name' do
      expect(primary_email_config).to receive(:friendly_email_personalize).with(user_name)
      workspace.default_friendly_email_personalize(user_name)
    end

    it 'handles blank values for user_name' do
      allow(primary_email_config).to receive(:friendly_email_personalize).with('').and_return('support@company.com')
      expect(workspace.default_friendly_email_personalize('')).to eq('support@company.com')
      allow(primary_email_config).to receive(:friendly_email_personalize).with(nil).and_return('support@company.com')
      expect(workspace.default_friendly_email_personalize(nil)).to eq('support@company.com')
    end
  end

  describe '#default_email' do
    before do
      allow(workspace).to receive(:primary_email_config).and_return(primary_email_config)
    end

    it 'returns reply_email from primary_email_config' do
      allow(primary_email_config).to receive(:reply_email).and_return('noreply@company.com')
      expect(primary_email_config).to receive(:reply_email)
      expect(workspace.default_email).to eq('noreply@company.com')
    end
  end

  describe '#to_liquid' do
    it 'returns hash with id and name for liquid templates' do
      result = workspace.to_liquid
      expect(result).to eq({
        'id' => 42,
        'name' => 'Test Workspace'
      })
    end

    it 'maps display_id to id' do
      workspace.display_id = 123
      result = workspace.to_liquid
      expect(result['id']).to eq(123)
    end

    it 'maps workspace name' do
      workspace.name = 'Custom Workspace'
      result = workspace.to_liquid
      expect(result['name']).to eq('Custom Workspace')
    end

    it 'handles nil value for workspace name' do
      workspace.name = nil
      result = workspace.to_liquid
      expect(result['name']).to be_nil
    end
  end

  describe '#active_ticket_fields' do
    let(:ticket_fields_relation) { double('TicketFieldsRelation') }
    let(:active_fields) { double('ActiveFields') }

    context 'when ticket fields association exists' do
      before do
        allow(workspace).to receive(:ticket_fields).and_return(ticket_fields_relation)
        allow(ticket_fields_relation).to receive(:active_fields).and_return(active_fields)
      end

      it 'returns active_fields from ticket_fields association for form rendering' do
        expect(workspace).to receive(:ticket_fields).and_return(ticket_fields_relation)
        expect(ticket_fields_relation).to receive(:active_fields).and_return(active_fields)
        expect(workspace.active_ticket_fields).to eq(active_fields)
      end
    end

    context 'when ticket fields association is missing' do
      before do
        allow(workspace).to receive(:ticket_fields).and_return(nil)
      end

      it 'raises NoMethodError when trying to call active_fields on nil association' do
        expect { workspace.active_ticket_fields }.to raise_error(NoMethodError)
      end
    end
  end

  describe '#ticket_fields_with_sections' do
    let(:ticket_field_relation) { instance_double('ActiveRecord::Relation') }
    let(:fields_with_sections) { instance_double('ActiveRecord::Relation') }
    let(:expected_includes) { [:section_fields, { sections: [:section_picklist_mappings, :section_fields], nested_ticket_fields: :flexifield_def_entry}, :workspace, :ws_field_mappings] }

    before do
      allow(Helpdesk::TicketField).to receive(:ticket_fields_ws_position).with(workspace.display_id).and_return(ticket_field_relation)
      allow(ticket_field_relation).to receive(:includes).with(*expected_includes).and_return(fields_with_sections)
    end

    it 'returns ticket fields with all associations for complex form rendering' do
      expect(workspace.ticket_fields_with_sections).to eq(fields_with_sections)
    end

    it 'queries workspace-scoped ticket fields by display ID' do
      expect(Helpdesk::TicketField).to receive(:ticket_fields_ws_position).with(42)
      workspace.ticket_fields_with_sections
    end

    it 'eagerly loads all required associations to optimize database queries' do
      expect(ticket_field_relation).to receive(:includes).with(*expected_includes)
      workspace.ticket_fields_with_sections
    end
  end

  describe '.local_workspace?' do
    context 'when determining workspace scope for permissions and access control' do
      it 'identifies global workspace as non-local for system-wide operations' do
        expect(described_class.local_workspace?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)).to be false
        expect(described_class.local_workspace?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)).to be false
        expect(described_class.local_workspace?('1')).to be false
      end

      it 'identifies non-global workspace IDs as local for workspace-specific operations' do
        expect(described_class.local_workspace?(2)).to be true
        expect(described_class.local_workspace?('42')).to be true
      end
    end

    context 'when handling edge cases in workspace identification' do
      it 'defaults to local workspace for invalid workspace ids' do
        expect(described_class.local_workspace?(0)).to be true
        expect(described_class.local_workspace?(-1)).to be true
        expect(described_class.local_workspace?(nil)).to be true
        expect(described_class.local_workspace?('')).to be true
        expect(described_class.local_workspace?('abc')).to be true
      end
    end
  end

  describe '#workspace_condition' do
    context 'when workspace is global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(true)
      end

      it 'returns display_id for global workspace' do
        expect(workspace.workspace_condition).to eq(workspace.display_id)
      end
    end

    context 'when workspace is not global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(false)
      end

      it 'returns display_id for non-global workspace' do
        expect(workspace.workspace_condition).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id])
      end
    end
  end

  describe '#workspace_api_name_condition' do
    context 'when workspace is global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(true)
      end

      it 'returns api_name for global workspace' do
        expect(workspace.workspace_api_name_condition).to eq(workspace.api_name)
      end
    end

    context 'when workspace is not global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(false)
      end

      it 'returns api_name for non-global workspace' do
        expect(workspace.workspace_api_name_condition).to eq([Account.current.global_workspace_from_cache.api_name, workspace.api_name])
      end
    end
  end

  describe '#items_by_workspace' do
    let(:module_name) { :business_rules }
    let(:association_relation) { instance_double('ActiveRecord::Relation') }
    let(:filtered_relation) { instance_double('ActiveRecord::Relation') }
    let(:item1) { instance_double('BusinessRule', workspace_id: 2) }
    let(:item2) { instance_double('BusinessRule', workspace_id: 1) }
    let(:item3) { instance_double('BusinessRule', workspace_id: 2) }
    let(:items_array) { [item1, item2, item3] }

    before do
      allow(workspace).to receive(:safe_send).with(module_name).and_return(association_relation)
      allow(association_relation).to receive(:where).and_return(filtered_relation)
    end

    context 'when items are present' do
      before do
        allow(filtered_relation).to receive(:size).and_return(3)
      end

      it 'calls safe_send, applies conditions, orders, and groups by workspace_id' do
        allow(filtered_relation).to receive(:order).and_return(items_array)

        options = { conditions: { state: 'active' }, order: { position: :asc } }
        result = workspace.items_by_workspace(module_name, **options)

        expect(workspace).to have_received(:safe_send).with(module_name)
        expect(association_relation).to have_received(:where).with(options[:conditions])
        expect(filtered_relation).to have_received(:order).with(options[:order])
        expect(result).to eq({ 2 => [item1, item3], 1 => [item2] })
      end
    end

    context 'when items are empty' do
      before do
        allow(filtered_relation).to receive(:size).and_return(0)
        allow(filtered_relation).to receive(:order)
      end

      it 'returns the relation without ordering or grouping' do
        result = workspace.items_by_workspace(module_name)

        expect(result).to eq(filtered_relation)
        expect(filtered_relation).not_to have_received(:order)
      end
    end
  end

  describe '#global_or_local_primary_email_config' do
    context 'when account is not MSP' do
      before do
        allow(Account.current).to receive(:msp?).and_return(false)
        allow(workspace).to receive(:primary_email_config).and_return(primary_email_config)
      end

      it 'returns primary_email_config without checking global workspace' do
        expect(workspace.global_or_local_primary_email_config).to eq(primary_email_config)
      end
    end

    context 'when account is MSP' do
      # Global email config from global workspace (fallback when local is nil)
      let(:global_email_config) do
        instance_double('EmailConfig', name: 'Global Email Config')
      end

      before do
        allow(Account.current).to receive(:msp?).and_return(true)
      end

      it 'returns primary_email_config when it is present without checking global workspace' do
        allow(workspace).to receive(:primary_email_config).and_return(primary_email_config)

        expect(workspace.global_or_local_primary_email_config).to eq(primary_email_config)
      end

      it 'returns global_workspace.primary_email_config when primary_email_config is not present' do
        allow(workspace).to receive(:primary_email_config).and_return(nil)
        allow(Workspace.global_workspace).to receive(:primary_email_config).and_return(global_email_config)

        result = workspace.global_or_local_primary_email_config
        expect(result).to eq(global_email_config)
        expect(result.name).to eq('Global Email Config')
      end
    end
  end

  describe '#optimised_ticket_fields_scoper' do
    let(:ticket_fields_only_scoper_result) { double('TicketFieldsOnlyScoper') }
    let(:ticket_fields_scoper_result) { double('TicketFieldsScoper') }

    context 'when account has cache_ticket_picklists enabled' do
      before do
        allow(Account.current).to receive(:cache_ticket_picklists?).and_return(true)
        allow(workspace).to receive(:ticket_fields_only_scoper).and_return(ticket_fields_only_scoper_result)
      end

      it 'returns ticket_fields_only_scoper' do
        expect(workspace.optimised_ticket_fields_scoper).to eq(ticket_fields_only_scoper_result)
      end
    end

    context 'when account has cache_ticket_picklists disabled' do
      before do
        allow(Account.current).to receive(:cache_ticket_picklists?).and_return(false)
        allow(workspace).to receive(:ticket_fields_scoper).and_return(ticket_fields_scoper_result)
      end

      it 'returns ticket_fields_scoper' do
        expect(workspace.optimised_ticket_fields_scoper).to eq(ticket_fields_scoper_result)
      end
    end
  end

  describe 'helper methods' do
    describe '#it?' do
      it 'returns true if workspace is IT template' do
        workspace.template_type = Workspace::TEMPLATE_TYPE[:it]
        expect(workspace.it?).to be true
      end
    end
  end

  describe '#scoped_condition' do
    context 'when workspace is global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(true)
      end

      it 'returns display_id for global workspace' do
        expect(workspace.scoped_condition).to eq(workspace.display_id)
      end
    end
    context 'when workspace is not global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(false)
      end

      it 'returns display_id for non-global workspace' do
        expect(workspace.scoped_condition).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, workspace.display_id])
      end
    end
  end

  describe '#ticket_fields' do
    let(:ticket_fields) { instance_double('Helpdesk::TicketField') }

    before do
      allow(Helpdesk::TicketField).to receive(:ticket_fields_ws_position).with(workspace.display_id).and_return(ticket_fields)
    end

    it 'returns ticket fields for workspace' do
      expect(workspace.ticket_fields).to eq(ticket_fields)
    end

    it 'queries workspace-scoped ticket fields by display ID' do
      expect(Helpdesk::TicketField).to receive(:ticket_fields_ws_position).with(42)
      workspace.ticket_fields
    end
  end

  describe '#all_ticket_fields' do
    let(:all_ticket_fields) { instance_double('ActiveRecord::Relation') }
    let(:all_ticket_fields_relation) { instance_double('ActiveRecord::Relation') }
    let(:expected_includes) { [:picklist_values, :flexifield_def_entry, :ws_field_mappings, :workspace] }

    before do
      allow(Helpdesk::TicketField).to receive(:where).with(parent_id: nil, workspace_id: workspace.display_id).and_return(all_ticket_fields)
      allow(all_ticket_fields).to receive(:includes).with(expected_includes).and_return(all_ticket_fields_relation)
    end

    it 'returns all ticket fields for workspace with associations' do
      expect(workspace.all_ticket_fields).to eq(all_ticket_fields_relation)
    end

    it 'queries workspace-scoped ticket fields by display ID' do
      expect(Helpdesk::TicketField).to receive(:where).with(parent_id: nil, workspace_id: 42).and_return(all_ticket_fields)
      workspace.all_ticket_fields
    end

    it 'eagerly loads all required associations to optimize database queries' do
      expect(all_ticket_fields).to receive(:includes).with(expected_includes)
      workspace.all_ticket_fields
    end
  end

  describe '#ticket_fields_and_picklist_values' do
    let(:ticket_fields_and_picklist_values) { instance_double('ActiveRecord::Relation') }
    let(:ticket_fields_and_picklist_values_relation) { instance_double('ActiveRecord::Relation') }
    let(:expected_includes) { [:ws_field_mappings, :workspace, picklist_values: :sub_picklist_values] }

    before do
      allow(Helpdesk::TicketField).to receive(:ticket_fields_ws_position).with(workspace.display_id).and_return(ticket_fields_and_picklist_values)
      allow(ticket_fields_and_picklist_values).to receive(:includes).with(*expected_includes).and_return(ticket_fields_and_picklist_values_relation)
    end

    it 'returns ticket fields and picklist values for workspace' do
      expect(workspace.ticket_fields_and_picklist_values).to eq(ticket_fields_and_picklist_values_relation)
    end

    it 'queries workspace-scoped ticket fields and picklist values by display ID' do
      expect(Helpdesk::TicketField).to receive(:ticket_fields_ws_position).with(42).and_return(ticket_fields_and_picklist_values)
      workspace.ticket_fields_and_picklist_values
    end

    it 'eagerly loads all required associations to optimize database queries' do
      expect(ticket_fields_and_picklist_values).to receive(:includes).with(*expected_includes)
      workspace.ticket_fields_and_picklist_values
    end
  end

  describe '#ticket_fields_only' do
    let(:ticket_fields_only_records) { instance_double('ActiveRecord::Relation') }

    before do
      allow(Helpdesk::TicketField).to receive(:ticket_fields_only_ws_position).with(workspace.display_id).and_return(ticket_fields_only_records)
    end

    it 'returns ticket fields only for workspace' do
      expect(workspace.ticket_fields_only).to eq(ticket_fields_only_records)
    end

    it 'queries workspace-scoped ticket fields only by display ID' do
      expect(Helpdesk::TicketField).to receive(:ticket_fields_only_ws_position).with(42).and_return(ticket_fields_only_records)
      workspace.ticket_fields_only
    end

  end

  describe '#problem_fields' do
    let(:problem_fields_records) { instance_double('Itil::ProblemField') }

    before do
      allow(Itil::ProblemField).to receive(:workspace_fields).with(workspace.display_id).and_return(problem_fields_records)
    end

    it 'returns problem fields for workspace' do
      expect(workspace.problem_fields).to eq(problem_fields_records)
    end

    it 'queries workspace-scoped problem fields by display ID' do
      expect(Itil::ProblemField).to receive(:workspace_fields).with(42).and_return(problem_fields_records)
      workspace.problem_fields
    end
  end

  describe '#change_fields' do
    let(:change_fields_records) { instance_double('Itil::ChangeField') }

    before do
      allow(Itil::ChangeField).to receive(:workspace_fields).with(workspace.display_id).and_return(change_fields_records)
    end

    it 'returns change fields for workspace' do
      expect(workspace.change_fields).to eq(change_fields_records)
    end

    it 'queries workspace-scoped change fields by display ID' do
      expect(Itil::ChangeField).to receive(:workspace_fields).with(42).and_return(change_fields_records)
      workspace.change_fields
    end
  end

  describe '#release_fields' do
    let(:release_fields_records) { instance_double('Itil::ReleaseField') }

    before do
      allow(Itil::ReleaseField).to receive(:workspace_fields).with(workspace.display_id).and_return(release_fields_records)
    end

    it 'returns release fields for workspace' do
      expect(workspace.release_fields).to eq(release_fields_records)
    end

    it 'queries workspace-scoped release fields by display ID' do
      expect(Itil::ReleaseField).to receive(:workspace_fields).with(42).and_return(release_fields_records)
      workspace.release_fields
    end
  end

  describe '#change_planning_fields' do
    let(:change_planning_fields_records) { instance_double('Itil::ChangeAnalysisField') }

    before do
      allow(Itil::ChangeAnalysisField).to receive(:workspace_fields).with(workspace.display_id).and_return(change_planning_fields_records)
    end

    it 'returns change planning fields for workspace' do
      expect(workspace.change_planning_fields).to eq(change_planning_fields_records)
    end

    it 'queries workspace-scoped change planning fields by display ID' do
      expect(Itil::ChangeAnalysisField).to receive(:workspace_fields).with(42).and_return(change_planning_fields_records)
      workspace.change_planning_fields
    end
  end

  describe '#change_custom_planning_fields' do
    let(:change_custom_planning_fields_records) { instance_double('ActiveRecord::Relation') }

    before do
      allow(Itil::ChangeAnalysisField).to receive(:workspace_fields).with(workspace.display_id).and_return(change_custom_planning_fields_records)
      allow(change_custom_planning_fields_records).to receive(:where).with(field_type: 'planning_field').and_return(change_custom_planning_fields_records)
    end

    it 'returns change custom planning fields for workspace' do
      expect(workspace.change_custom_planning_fields).to eq(change_custom_planning_fields_records)
    end

    it 'queries workspace-scoped change custom planning fields by display ID' do
      expect(Itil::ChangeAnalysisField).to receive(:workspace_fields).with(42).and_return(change_custom_planning_fields_records)
      workspace.change_custom_planning_fields
    end
  end

  describe '.current_workspace' do
    let(:workspace_id) { 42 }
    let(:workspaces_hash) { { workspace_id => workspace } }
    let(:current_account) { Account.current }

    context 'when the block executes' do
      before do
        instance_var_key = "@current_workspace_#{workspace_id}"
        current_account.remove_instance_variable(instance_var_key) if current_account.instance_variable_defined?(instance_var_key)
        allow(Account).to receive(:current).and_return(current_account)
        allow(current_account).to receive(:all_ws_from_cache_by_display_id).and_return(workspaces_hash)
      end
      it 'executes the block on first call when instance variable is not set' do
        expect(current_account).to receive(:all_ws_from_cache_by_display_id).and_return(workspaces_hash)
        Workspace.current_workspace(workspace_id)
      end

      it 'returns Account.current when all_ws_from_cache_by_display_id is not present' do
        allow(current_account).to receive(:all_ws_from_cache_by_display_id).and_return({})
        expect(Workspace.current_workspace(workspace_id)).to eq(current_account)
      end

      it 'returns Account.current when workspace_id is nil' do
        allow(current_account).to receive(:all_ws_from_cache_by_display_id).and_return({})
        expect(Workspace.current_workspace(nil)).to eq(current_account)
      end
    end

    context 'when memoization prevents block execution' do
      before do
        instance_var_key = "@current_workspace_#{workspace_id}"
        current_account.instance_variable_set(instance_var_key, workspace) unless current_account.instance_variable_defined?(instance_var_key)
        allow(Account).to receive(:current).and_return(current_account)
        allow(current_account).to receive(:all_ws_from_cache_by_display_id).and_return(workspaces_hash)
      end

      it 'does not execute the block when instance variable is already set' do
        expect(current_account).not_to receive(:all_ws_from_cache_by_display_id)
        expect(Workspace.current_workspace(workspace_id)).to eq(workspace)
      end
    end
  end

  describe '.bound_identifier' do
    context 'when workspace is global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(true)
      end

      it 'returns account when workspace is global' do
        expect(Workspace.bound_identifier(workspace)).to eq(Account.current)
      end
    end

    context 'when workspace is not global' do
      before do
        allow(workspace).to receive(:global_workspace?).and_return(false)
      end

      it 'returns workspace when workspace is not global' do
        expect(Workspace.bound_identifier(workspace)).to eq(workspace)
      end
    end
  end

  describe '.ws_execution_rules_order' do
    let(:item1) { instance_double('BusinessRule', workspace_id: 2, position: 1) }
    let(:item2) { instance_double('BusinessRule', workspace_id: 1, position: 2) }
    let(:item3) { instance_double('BusinessRule', workspace_id: 2, position: 3) }
    let(:items_relation) { instance_double('ActiveRecord::Relation') }
    let(:ordered_items) { [item1, item3, item2] }

    context 'when items are present' do
      before do
        allow(items_relation).to receive(:order).and_return(ordered_items)
      end

      it 'uses default order params when none provided and groups by workspace_id' do
        result = Workspace.ws_execution_rules_order(items_relation)

        expect(items_relation).to have_received(:order).with(workspace_id: :desc, position: :asc)
        expect(result).to eq([item1, item3, item2])
      end

      it 'uses custom order_params when provided' do
        custom_order = { workspace_id: :asc, position: :desc }
        allow(items_relation).to receive(:order).with(custom_order).and_return(ordered_items)

        result = Workspace.ws_execution_rules_order(items_relation, **custom_order)

        expect(items_relation).to have_received(:order).with(custom_order)
        expect(result).to eq([item1, item3, item2])
      end
    end

    context 'when items are empty' do
      let(:empty_relation) { instance_double('ActiveRecord::Relation') }
      let(:empty_array) { [] }

      before do
        allow(empty_relation).to receive(:order).and_return(empty_array)
      end

      it 'returns empty array when no items present' do
        result = Workspace.ws_execution_rules_order(empty_relation)
        expect(result).to eq([])
      end
    end
  end

  describe '.mode_based_workspace_id' do
    it 'returns global workspace id when multi_workspace_mode is true and fetch_accessible_workspace_ids is greater than 1' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
      allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([1, 2])

      expect(Workspace.mode_based_workspace_id).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
    it 'returns primary workspace id when multi_workspace_mode is false or fetch_accessible_workspace_ids is less than 2' do
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      allow(Workspace).to receive(:fetch_accessible_workspace_ids).and_return([1])

      expect(Workspace.mode_based_workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '.primary_workspace_display_id' do
    it 'returns primary workspace id' do
      expect(Workspace.primary_workspace_display_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end
  end

  describe '#to_xml' do
    it 'returns XML string' do
      xml_output = workspace.to_xml
      expect(xml_output).to be_a(String)
      expect(xml_output).to include('<?xml')
      expect(xml_output).to include('<workspace>')
    end
  end
end
