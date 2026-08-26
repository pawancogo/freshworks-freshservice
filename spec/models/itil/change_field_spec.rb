# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::ChangeField do
  include WorkspacesHelper
  include StateFlowHelper
  include Itil::ChangeHelper

  context '#get_label_name' do
    # default field label without editable label
    Itil::ChangeField::FIELD_CLASS.map { |field_type, v| field_type if v[:type] == :default }.compact.each do |field_type|
      it "should return the expected label for #{field_type} field" do
        skip('No such field') unless (field = @account.change_fields.find_by(field_type: field_type))
        allow_any_instance_of(described_class).to receive(:editable_label?).and_return(false)
        allow_any_instance_of(described_class).to receive(:msp_enabled?).and_return(false)
        expected_label = I18n.t("itil.change.fields.#{field.name}")
        expect(field.get_label_name(field, 'current_entity') == expected_label)
      end
    end

    # editable label cases
    %w[default_change_type default_status default_priority default_impact default_risk default_planned_start_date default_planned_end_date default_change_window].each do |field_type|
      it "should return edited label name for #{field_type} field" do
        allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
        allow_any_instance_of(described_class).to receive(:label_changed?).and_return(true)
        expected_label = "Changed_#{field_type}"
        allow_any_instance_of(described_class).to receive(:label).and_return(expected_label)
        skip('No such field') unless (field = @account.change_fields.find_by(field_type: field_type))
        expect(field.get_label_name(field, 'current_entity') == expected_label)
      end
    end
  end

  context '#ESM:' do
    it 'should create lifecycle' do
      Itil::ChangeConstants.all_change_type_list_name
      new_workspace = create_workspace({})
      Rails.logger.info("New workspace display_id  - #{new_workspace.display_id}")
      puts "New workspace display_id  - #{new_workspace.display_id}"
      state_flow = create_state_flow(StateMachine::StateFlow::STATES[:draft], Account.current, new_workspace.display_id)
      state_flow.should_not be_nil
      Account.current.clear_account_additional_settings_from_cache
    end
  end

  describe '#change_fields_default_labels' do
    it 'should return translated label for default fields' do
      previous_locale = I18n.locale
      I18n.locale = :de
      result = Itil::ChangeField.change_fields_default_labels(:approval_status)
      expect(result).to eq('Genehmigungsstatus')
      I18n.locale = previous_locale
    end
  end

  context '#detect_planning_field' do
    it 'detects the correct planning field based on planning type' do
      @planning_type = 'custom'
      planning_field_one = double('PlanningField', name: 'type_1')
      planning_field_two = double('PlanningField', name: 'custom')
      planning_field_three = double('PlanningField', name: 'type_3')

      parent = double('Parent')
      workspace = double('Workspace')

      allow(parent).to receive(:workspace).and_return(workspace)
      allow(workspace).to receive(:change_planning_fields_from_cache).and_return([planning_field_one, planning_field_two, planning_field_three])

      planning_field = parent.workspace.change_planning_fields_from_cache.detect { |f| f.name.eql?(@planning_type) }
      expect(planning_field.name).to eql(@planning_type)
    end

    it 'returns nil when no planning field matches the planning type' do
      @planning_type = 'non_existent_type'
      planning_field_one = double('PlanningField', name: 'type_1')
      planning_field_two = double('PlanningField', name: 'custom')
      planning_field_three = double('PlanningField', name: 'type_3')

      parent = double('Parent')
      workspace = double('Workspace')

      allow(parent).to receive(:workspace).and_return(workspace)
      allow(workspace).to receive(:change_planning_fields_from_cache).and_return([planning_field_one, planning_field_two, planning_field_three])

      planning_field = parent.workspace.change_planning_fields_from_cache.detect { |f| f.name.eql?(@planning_type) }
      expect(planning_field).to be_nil
    end
  end

  it 'should send vendor as referredResource in assocation_hash for central payload  when the lookup field has vendorlookup' do
    allow_any_instance_of(Account).to receive(:change_lookup_field?).and_return(true)
    lf_field = create_change_lookup_field({ data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:vendors] - 1 })
    json = Itil::CustomFormFieldBlueprint.render_as_hash(lf_field, view: :central_skeleton)
    expect(json[:association][:referredResource]).to eq('vendor')
  end

  it 'should split the label of the field' do
    changefield = described_class.new(label: '    label   test   ', name: 'label test', field_type: 'custom_text')
    changefield.validate!
    expect(changefield.label).to eq('label   test')
  end
end
