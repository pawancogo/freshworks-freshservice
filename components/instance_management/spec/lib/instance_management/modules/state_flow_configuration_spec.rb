# frozen_string_literal: true
require_relative('../../../spec_helper')

RSpec.describe InstanceManagement::Modules::StateFlowConfiguration, instance_management: true do
  include TicketHelper
  include StateFlowHelper
  include Itil::ChangeHelper
  include Itil::AdminHelper
  include WorkspaceHelper

  before_all do
    @account = @source_account
  end

  it_should_behave_like :ConfigurationActions, {module_name: 'StateFlowConfiguration', _partial_status: false, _partial_status: false, global: false, versioning_enabled_module: true }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  it 'should resolve entry criteria' do
    workspace_id = Workspace.current.display_id
    text = create_custom_field('change', {field_type: 'custom_text', workspace_id: workspace_id })
    drop = create_custom_field('change', {field_type: 'custom_dropdown', workspace_id: workspace_id })
    ms_drop = create_change_multiselect_dropdown_field(workspace_id)

    model_hash = {
      entry_criteria: [
        {
          name: "approval_status",
          value: 1,
          operator: "is"
        },
        {
          name: "change_impact",
          value: "",
          operator: "is_not"
        },
        {
          fields: {
            drop.api_name => {
              name: drop.api_name,
              value: "",
              operator: "is_not",
              custom_field: true
            },
            text.api_name => {
              name: text.api_name,
              value: "",
              operator: "is_not",
              custom_field: true
            },
            ms_drop.api_name => {
              name: ms_drop.api_name,
              value: "",
              operator: "is_not",
              custom_field: true,
              field_type: 'custom_multi_select_dropdown'
            }
          }
        }
      ]
    }
    handler = InstanceManagement::Modules::StateFlowConfiguration.new

    # to resolve text field
    allow_any_instance_of(InstanceManagement::Modules::StateFlowConfiguration).to receive(:resolve).and_return(text.id)
    handler.safe_send(:resolve_entry_criteria, model_hash)

    # to handle blank value
    allow_any_instance_of(InstanceManagement::Modules::StateFlowConfiguration).to receive(:resolve).and_return(nil)
    handler.safe_send(:resolve_entry_criteria, model_hash)

    # to handle field nil case
    allow_any_instance_of(InstanceManagement::Modules::StateFlowConfiguration).to receive(:resolve).and_return('123456')
    handler.safe_send(:resolve_entry_criteria, model_hash)

    # to handle multiselect field
    allow_any_instance_of(InstanceManagement::Modules::StateFlowConfiguration).to receive(:resolve).and_return(ms_drop.id)
    handler.safe_send(:resolve_entry_criteria, model_hash)
  end

  it 'should transform entry criteria' do
    workspace_id = Workspace.current.display_id
    text = create_custom_field('change', {field_type: 'custom_text', workspace_id: workspace_id })
    drop = create_custom_field('change', {field_type: 'custom_dropdown', workspace_id: workspace_id })
    ms_drop = create_change_multiselect_dropdown_field(workspace_id)

    model_hash = {
      condition_data: [
        {
          name: "approval_status",
          value: 1,
          operator: "is"
        }
      ],
      entry_criteria: [
        {
          name: "approval_status",
          value: 1,
          operator: "is"
        },
        {
          name: "change_impact",
          value: "",
          operator: "is_not"
        },
        {
          fields: {
            drop.api_name => {
              name: drop.api_name,
              value: "",
              operator: "is_not",
              custom_field: true
            },
            text.api_name => {
              name: text.api_name,
              value: "",
              operator: "is_not",
              custom_field: true
            },
            ms_drop.api_name => {
              name: ms_drop.api_name,
              value: "",
              operator: "is_not",
              custom_field: true,
              field_type: 'custom_multi_select_dropdown'
            }
          }
        }
      ]
    }

    allow_any_instance_of(StateMachine::StateFlow).to receive(:entry_criteria).and_return(model_hash[:entry_criteria])
    handler = StateMachine::StateTransitionTransformer.new
    handler.safe_send(:transform_entry_criteria, model_hash, Account.current.stateflows.first)

    handler = StateMachine::StateFlowTransformer.new
    handler.safe_send(:transform_condition_data, model_hash, Account.current.stateflows.first)
  end

  let(:configuration) { described_class.new }

  describe '#import_draft' do
    let(:state_transitions) do
      [
        { from_state: 'start', to_state: 'end', conditions: [] }
      ]
    end
    let(:model_hash) do
      {
        name: 'Test Draft Flow',
        state_transitions: state_transitions
      }
    end
    let(:child_stateflow) { nil }
    let(:current_stateflow) { instance_double('StateMachine::StateFlow', id: 789) }
    let(:new_child_stateflow) { instance_double('StateMachine::StateFlow', id: 999) }
    let(:stateflow_class) { class_double('StateMachine::StateFlow').as_stubbed_const }

    before do
      allow(configuration).to receive(:scoper).and_return(stateflow_class)
      allow(stateflow_class).to receive(:new).and_return(new_child_stateflow)
      allow(configuration).to receive(:resolve_columns)
      allow(configuration).to receive(:build_state_transitions)
      allow(new_child_stateflow).to receive(:assign_attributes)
      allow(new_child_stateflow).to receive(:parent_id=)
      allow(new_child_stateflow).to receive(:save!)
    end

    context 'when model_hash is present' do
      it 'creates a new child stateflow' do
        configuration.send(:import_draft, model_hash, child_stateflow, current_stateflow)

        expect(stateflow_class).to have_received(:new).with({ name: model_hash[:name] })
        expect(configuration).to have_received(:resolve_columns).with(model_hash, :draft)
        expect(configuration).to have_received(:build_state_transitions).with(state_transitions, new_child_stateflow)
        expect(new_child_stateflow).to have_received(:assign_attributes).with(model_hash)
        expect(new_child_stateflow).to have_received(:parent_id=).with(current_stateflow.id)
        expect(new_child_stateflow).to have_received(:save!)
      end
    end

    context 'when model_hash is blank' do
      it 'returns without creating child stateflow' do
        configuration.send(:import_draft, nil, child_stateflow, current_stateflow)

        expect(stateflow_class).not_to have_received(:new)
        expect(configuration).not_to have_received(:resolve_columns)
        expect(configuration).not_to have_received(:build_state_transitions)
      end

      it 'returns when model_hash is empty' do
        configuration.send(:import_draft, {}, child_stateflow, current_stateflow)

        expect(stateflow_class).not_to have_received(:new)
        expect(configuration).not_to have_received(:resolve_columns)
        expect(configuration).not_to have_received(:build_state_transitions)
      end
    end

    context 'when current_stateflow is nil' do
      let(:current_stateflow) { nil }

      it 'creates child stateflow without setting parent_id' do
        configuration.send(:import_draft, model_hash, child_stateflow, current_stateflow)

        expect(new_child_stateflow).not_to have_received(:parent_id=)
        expect(new_child_stateflow).to have_received(:save!)
      end
    end
  end

  describe '#construct_hyperlink' do
    let(:model) { instance_double('StateMachine::StateFlow', id: 789, workspace_id: 123) }

    it 'returns the correct hyperlink format' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to eq('/ws/123/admin/change_management/789')
    end

    it 'uses the model workspace_id and id' do
      result = configuration.send(:construct_hyperlink, model)
      expect(result).to include(model.workspace_id.to_s)
      expect(result).to include(model.id.to_s)
    end
  end

  describe '#fallback_url' do
    it 'returns the correct fallback url format' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to eq('/ws/456/admin/change_management')
    end

    it 'includes the provided workspace_id' do
      workspace_id = 789
      result = configuration.send(:fallback_url, workspace_id)
      expect(result).to include(workspace_id.to_s)
    end

    it 'maintains consistent URL structure' do
      result = configuration.send(:fallback_url, 456)
      expect(result).to start_with('/ws/')
      expect(result).to end_with('/admin/change_management')
    end
  end

  private

  def model_for_api_name(flow_name = Faker::Name.name)
    prev_user = User.current
    User.reset_current
    create_change_lifecycle(Account.current, Workspace.current.display_id, true, {name: flow_name, state_properties: {}})
  ensure
    prev_user&.make_current
  end

  def update_api_name_attribute(model)
    prev_user = User.current
    User.reset_current
    model.update(name: Faker::Name.name)
  ensure
    prev_user&.make_current
  end

  def model_scoper
    Account.current.stateflows.where(workspace_id: Workspace.current.display_id)
  end

  def successful_import_model
    create_change_lifecycle(@source_account, @source_workspace.display_id)
  end

  def expected_keys
    [:condition_data, :description, :last_updated_user, :name, :parent_id, :state_list, :state_properties, :state_transitions, :status, :child_stateflow]
  end

  def update_attribute_value
    [:name, Faker::Name.name]
  end

  def new_model_data_from_source
    create_change_lifecycle(@source_account, @source_workspace.display_id, true)
  end

  def create_change_lifecycle(account, workspace_id, custom_field = false, opts = {})
    change_statuses = Itil::Status.status_id_by_key(account, 'change')&.keys
    locked_fields = [-1, -2, -3, -4, -5]
    create_change_fields(workspace_id) if custom_field
    custom_fields = Account.current.change_fields.where("field_type LIKE ?", "%custom_%")
    locked_fields |= custom_fields.collect(&:id)
    options = { state_list: change_statuses, state_properties: { 'field_lock_config' => { change_statuses.first.to_s => locked_fields } } }
    options.merge!(opts)
    create_state_flow(StateMachine::StateFlow::STATES[:active], account, workspace_id, nil, options)
  end

  def create_change_fields(workspace_id)
    create_custom_field('change', {field_type: 'custom_text', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_dropdown', workspace_id: workspace_id })
    create_change_date_field(workspace_id)
    create_change_multiselect_dropdown_field(workspace_id)
    create_change_lookup_field(workspace_id: workspace_id)
    create_change_multi_lookup_field(workspace_id: workspace_id)
    create_custom_field('change', {field_type: 'nested_field', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_paragraph', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_decimal', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_checkbox', workspace_id: workspace_id })
    create_custom_field('change', {field_type: 'custom_number', workspace_id: workspace_id })
  end

  def model_dependency_list
    %w(Itil::ChangeField Itil::ChangeField)
  end

  def new_model_data_with_dependency
    Account.current.change_fields.where("field_type LIKE ?", "%custom_%").destroy_all
    create_change_lifecycle(Account.current, Workspace.primary_workspace.display_id, false)
  end

  def max_name_length
    95
  end

  def duplicated_value
    ")()"
  end
end
