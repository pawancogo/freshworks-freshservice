# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::UserFieldConfiguration, instance_management: true do

  include ContactFieldsHelper

  it_should_behave_like :ConfigurationActions, {module_name: 'UserFieldConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it "imports user fields with same position as source during clone" do
    @source_account.make_current
    @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    contact_form = Account.current.contact_form
    checkbox_field = contact_form.all_custom_checkbox_fields.first || create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true"))
    model_hash = ContactFieldBlueprint.render_as_hash(checkbox_field, view: :config_export)

    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    existing_field = Account.current.contact_form.all_custom_checkbox_fields.detect { |field| field.api_name == checkbox_field.api_name }
    Account.current.contact_form.delete_field(existing_field.id, false) if existing_field.present?
    test_instance = "InstanceManagement::Modules::UserFieldConfiguration".constantize.new
    test_instance.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
    status, _imported_model_id, imported_model = test_instance.import(nil, checkbox_field.api_name, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.position).to eql(checkbox_field.position)
  end

  it "imports default user fields during clone" do
    @source_account.make_current
    @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    contact_form = Account.current.contact_form
    default_field = contact_form.default_fields.first
    model_hash = ContactFieldBlueprint.render_as_hash(default_field, view: :config_export)

    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    existing_field = Account.current.contact_form.default_fields.detect { |field| field.api_name == default_field.api_name }
    existing_field.destroy if existing_field.present?
    test_instance = "InstanceManagement::Modules::UserFieldConfiguration".constantize.new
    test_instance.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
    status, _imported_model_id, imported_model = test_instance.import(nil, default_field.api_name, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.position).to eql(default_field.position)
  end

  it "imports user field with user field group" do
    @source_account.make_current
    @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    user_field_group = @source_account.user_field_groups.where(api_name: 'additional_information').last || UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:all_admins], view_access_role_ids: [], edit_access_role_ids: [])
    source_field = create_contact_field(cf_params(type: "checkbox", field_type: "custom_checkbox", label: Faker::Name.name, editable_in_signup: "true", user_field_group_id: user_field_group.id))
    model_hash = ContactFieldBlueprint.render_as_hash(source_field, view: :config_export)

    @target_account.make_current
    @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    existing_field = Account.current.contact_form.all_custom_checkbox_fields.detect { |field| field.api_name == source_field.api_name }
    Account.current.contact_form.delete_field(existing_field.id, false) if existing_field.present?
    test_instance = "InstanceManagement::Modules::UserFieldConfiguration".constantize.new
    test_instance.operation_context = InstanceManagement::ConfigSet.operation_contexts[:clone_account]
    status, _imported_model_id, imported_model = test_instance.import(nil, source_field.api_name, model_hash)
    expect(status).to eql(InstanceManagement::ConfigSetItem.statuses[:completed])
    expect(imported_model.user_field_group.api_name).to eql(source_field.user_field_group.api_name)
  end

  describe '#api name case' do
    context 'format_api_name' do
      it 'should return the format of api name for contact_field custom field' do
        label = Faker::Name.name
        model = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: label, custom_field_choices_attributes:
                                                 [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                   { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                   { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                   { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
        Account.current.contact_form.clear_contact_fields_cache
        expect(model.safe_send(:format_api_name)).to_not(be_nil)
        default_field = Account.current.all_contact_fields.select { |x| x.default_field? }.first
        expect(default_field.safe_send(:format_api_name)).to_not(be_nil)
      end
    end
  end

  describe "User Field choices - api_name cases" do
    it 'Should import the model choices api_name' do
      @source_account.make_current
      @source_workspace = @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
      label = Faker::Name.name
      model = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: label, custom_field_choices_attributes:
                                               [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                 { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                 { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                 { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
      Account.current.contact_form.clear_contact_fields_cache
      expected_api_name = model.api_name_generator.call(model)
      expect(model.api_name).to eq(expected_api_name)
      choices_list = ["#{model.api_name}::choice1", "#{model.api_name}::choice2", "#{model.api_name}::choice3", "#{model.api_name}::choice4"]
      expect(model.custom_field_choices.collect(&:api_name)).to eq(choices_list)
      model_hash = described_class.new.export(model.reload)
      export_hash = model_hash.dup
      @target_account.make_current
      @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, model.api_name, source_data)
      target_model = model_scoper.find_by(api_name: model.api_name, account_id: @target_account.id)
      target_model_hash = described_class.new.export(target_model.reload)
      expect(JsonCompare.get_diff(target_model_hash, export_hash)).to eq({})
      @source_account.make_current
    end

    it 'Should import the contact field dump choices api_name' do
      @source_account.make_current
      @source_workspace = @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
      label = Faker::Name.name
      model = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: label, custom_field_choices_attributes:
                                               [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                 { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                 { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                 { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
      Account.current.contact_form.clear_contact_fields_cache
      model.custom_field_choices.each { |a| a.update(value: "#{a.value} updated") }
      model_hash = described_class.new.export(model.reload)
      export_hash = model_hash.dup
      @target_account.make_current
      @target_workspace = @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
      source_data = model_hash.deep_dup
      described_class.new.import(nil, model.api_name, source_data)
      target_model = model_scoper.find_by(api_name: model.api_name, account_id: @target_account.id)
      target_model_hash = described_class.new.export(target_model.reload)
      expect(JsonCompare.get_diff(target_model_hash, export_hash)).to eq({})
      @source_account.make_current
    end

    it 'should create model with same name' do
      label = Faker::Name.name
      model = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: label, custom_field_choices_attributes:
                                               [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                 { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                 { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                 { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
      Account.current.contact_form.clear_contact_fields_cache
      choice = model.custom_field_choices.first
      choice_list = { value: choice.value, position: choice.position }
      expected = model.update(custom_field_choices_attributes: [choice_list])
      expect(expected).to eq(true)
    end

    it 'Should delete and create the destroy field choices to verify api_name' do
      label = Faker::Name.name
      model = create_contact_field(cf_params({ type: 'dropdown', field_type: 'custom_dropdown', label: label, custom_field_choices_attributes:
                                               [ { 'value': 'choice1', 'position': 1, '_destroy': 0 },
                                                 { 'value': 'choice2', 'position': 2, '_destroy': 0 },
                                                 { 'value': 'choice3', 'position': 3, '_destroy': 0 },
                                                 { 'value': 'choice4', 'position': 4, '_destroy': 0 }] }))
      Account.current.contact_form.clear_contact_fields_cache
      choice = model.custom_field_choices.first
      choice_list = { value: choice.value, position: choice.position, api_name: choice.api_name }
      choice.destroy
      model.update(custom_field_choices_attributes: [choice_list])
      expect(model.reload.custom_field_choices.find_by(value: choice_list[:value])&.api_name).to eq(choice_list[:api_name])
    end
  end

  it 'should find status config by api_name' do
    @account = Account.current
    module_handler = InstanceManagement::Modules::UserFieldConfiguration.new
    value = module_handler.find_child_config_by_api_name(:ContactFieldChoiceConfiguration, :random, Workspace.current)
    expect(value).to be_nil
  end

  it 'should test verify_all_configurations method' do
    described_class.new.safe_send(:verify_all_configurations)
  end

  it '#update_dependency_im_configuration should not raise exception when agent record is missing' do
    test_instance = ContactFieldData.new
    allow(test_instance).to receive(:user).and_return(@agent)
    allow(@agent).to receive(:im_dependency_root).and_return(nil)

    expect do
      test_instance.safe_send(:update_dependency_im_configuration)
    end.not_to raise_error

    @agent.unstub(:im_dependency_root)

    allow(@agent).to receive(:im_dependency_root).and_return(@agent)
    allow(@agent).to receive(:populate_configuration).and_return(nil)

    expect do
      test_instance.safe_send(:update_dependency_im_configuration)
    end.not_to raise_error

    @agent.unstub(:im_dependency_root)
    @agent.unstub(:populate_configuration)
  end

  private

  def successful_import_model
    Account.current.all_contact_fields.last
  end

  def expected_keys
    %i[name label label_in_portal visible_in_portal editable_in_portal field_type required_for_agent required_in_portal editable_in_signup position field_options required_for_admin editable_by_admin visible_in_agent_portal editable_in_agent_portal required_in_agent_portal field_group api_name user_field_group_api_name]
  end

  def update_attribute_value
    [:position, 10]
  end

  def new_model_data_from_source
    create_contact_field(cf_params(type: "text", field_type: "custom_text", label: Faker::Name.name, editable_in_signup: "true"))
  end

  def model_for_api_name(label = nil)
    create_contact_field(cf_params(type: "text", field_type: "custom_text", label: label || Faker::Name.name, editable_in_signup: "true"))
  end

  def model_scoper
    Account.current.all_contact_fields
  end

  def update_api_name_attribute(model)
    model.update(label: Faker::Name.name)
  end

  def api_name_attribute
    :label
  end
end
