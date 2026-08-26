# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::TicketTaskFieldConfiguration, type: :helper, instance_management: true do

  include_examples :ConfigurationActions, {module_name: 'TicketTaskFieldConfiguration', _partial_status: false, _dependencies: false, global: true}

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  let(:configuration) { described_class.new }

  describe '#construct_hyperlink' do
    let(:model) { instance_double('Model', workspace_id: 123) }

    it 'constructs the correct hyperlink for ticket task fields' do
      expected_url = '/ws/123/admin/form_fields/ticket#task_fields'
      expect(configuration.send(:construct_hyperlink, model)).to eq(expected_url)
    end

    it 'uses the workspace_id from the model' do
      model = instance_double('Model', workspace_id: 456)
      expected_url = '/ws/456/admin/form_fields/ticket#task_fields'
      expect(configuration.send(:construct_hyperlink, model)).to eq(expected_url)
    end
  end

  describe '#fallback_url' do
    it 'constructs the correct fallback URL with given workspace_id' do
      workspace_id = 789
      expected_url = '/ws/789/admin/form_fields/ticket#task_fields'
      expect(configuration.send(:fallback_url, workspace_id)).to eq(expected_url)
    end

    it 'handles different workspace_id values' do
      workspace_id = 101
      expected_url = '/ws/101/admin/form_fields/ticket#task_fields'
      expect(configuration.send(:fallback_url, workspace_id)).to eq(expected_url)
    end

    it 'returns a string with the correct format' do
      workspace_id = 999
      result = configuration.send(:fallback_url, workspace_id)
      expect(result).to be_a(String)
      expect(result).to match(%r{^/ws/\d+/admin/form_fields/ticket#task_fields$})
    end
  end

  context 'should test import_choices with task_custom_status enabled' do

    before(:each) do
      reset_task_form(@source_account, :ticket)
      reset_task_form(@target_account, :ticket)
      @source_account.make_current
    end

    after(:each) do
      reset_task_form(@source_account, :ticket)
      reset_task_form(@target_account, :ticket)
    end

    it 'custom status choice create in clone' do
      ds_field = @source_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      choice_arr = fetch_choices_hash(ds_field)
      choice_arr << choice_data(5, 5)
      model_hash = ServiceFormFieldBlueprint.render_as_hash(ds_field, view: :config_export)
      model_hash[:choices] = choice_arr
      @source_account.ticket_task_form.update_field(ds_field.id, model_hash.except(:name))
      ds_field_src = @source_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }

      model_hash = ServiceFormFieldBlueprint.render_as_hash(ds_field, view: :config_export)
      _status, _imported_model_id, _imported_model = import_config_item_in_target(InstanceManagement::Modules::TicketTaskFieldConfiguration.new, ds_field.api_name, model_hash)

      ds_field_trg = @target_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      src_choice = ds_field_src.choices.find { |choice| choice.id.to_i.eql?(5) }
      trg_choice = ds_field_trg.choices.find { |choice| choice.id.to_i.eql?(5) }

      expect(src_choice.value).to eq(trg_choice.value)
    end

    it 'custom status choice position changes in clone' do
      ds_field = @source_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      choice_arr = fetch_choices_hash(ds_field)
      choice_arr << choice_data(5, 5)
      model_hash = ServiceFormFieldBlueprint.render_as_hash(ds_field, view: :config_export)
      model_hash[:choices] = choice_arr
      @source_account.ticket_task_form.update_field(ds_field.id, model_hash.except(:name), false)

      default_status_values = FormService::ItTaskFields::DEFAULT_STATUS_CHOICES.collect { |i| i[:value] }
      ds_field_src = @source_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }

      model_hash = ServiceFormFieldBlueprint.render_as_hash(ds_field_src, view: :config_export)
      model_hash[:choices] = fetch_choices_hash(ds_field_src)
      custom_choice = model_hash[:choices].find { |choice| !choice[:value].in?(default_status_values) }
      model_hash[:choices][-1] = model_hash[:choices][0]
      model_hash[:choices][0] = custom_choice
      @source_account.ticket_task_form.update_field(ds_field_src.id, model_hash.except(:name), false)

      _status, _imported_model_id, _imported_model = import_config_item_in_target(InstanceManagement::Modules::TicketTaskFieldConfiguration.new, ds_field.api_name, model_hash)
      ds_field_trg = @target_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      trg_choice = ds_field_trg.choices.find { |choice| choice.position.to_i.eql?(1) }
      src_choice = ds_field_src.choices.find { |choice| choice.id.to_i.eql?(5) }
      expect(src_choice.value).to eq(trg_choice.value)
    end

    it 'custom status choice creating with top positions' do
      ds_field = @source_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      choice_arr = fetch_choices_hash(ds_field)
      choice_id = rand(1000..2000)
      choice_arr << choice_data(choice_id, 1)
      choice_arr[0][:position] = 4
      model_hash = ServiceFormFieldBlueprint.render_as_hash(ds_field, view: :config_export)
      model_hash[:choices] = choice_arr
      @source_account.ticket_task_form.update_field(ds_field.id, model_hash.except(:name))

      model_hash = ServiceFormFieldBlueprint.render_as_hash(ds_field, view: :config_export)
      _status, _imported_model_id, _imported_model = import_config_item_in_target(InstanceManagement::Modules::TicketTaskFieldConfiguration.new, ds_field.api_name, model_hash)

      ds_field_trg = @target_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      ds_field_src = @source_account.ticket_task_form.fields.find { |field| field.name.eql?('status') }
      trg_choice = ds_field_trg.choices.find { |choice| choice.position.to_i.eql?(1) }
      src_choice = ds_field_src.choices.find { |choice| choice.id.to_i.eql?(choice_id) }

      expect(src_choice.value).to eq(trg_choice.value)
    end
  end

  private

  def successful_import_model
    Account.current.ticket_task_form.create_field(field_data, true)
  end

  def expected_keys
    %i[name label type default deleted required visible editable column_type_blob internal placeholder field_options choices]
  end

  def update_attribute_value
    [:label, Faker::Name.name]
  end

  def new_model_data_from_source
    Account.current.ticket_task_form.create_field(field_data, true)
  end

  def field_data
    choice1_name = Faker::Lorem.word
    choice2_name = Faker::Lorem.word
    {
      label: Faker::Name.name,
      type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      default: false,
      deleted: false,
      required: false,
      visible: true,
      field_options: {},
      choices: [
        {
          internal_name: choice1_name,
          value: choice1_name,
          position: 1
        },
        {
          internal_name: choice2_name,
          value: choice2_name,
          position: 2
        }
      ]
    }
  end

  def fetch_choices_hash(field)
    JSON.parse(field.choices.to_json).each { |choice| choice.symbolize_keys! }
  end

  def reset_task_form(account, mod)
    account.make_current
    account.send("#{mod}_task_form").destroy
    task_form = account.send("build_#{mod}_task_form", { name: "#{mod.to_s.titleize} Task Form".freeze, fields: FormService::ItTaskFields.get_default_fields })
    task_form.save
  end

  def choice_data(id, position)
    {
      id: id,
      value: Faker::Lorem.word,
      position: position,
      editable: true,
      custom: true,
      choice_options: {
        'ola_timer' => true,
        'deleted' => false
      }
    }
  end
end
