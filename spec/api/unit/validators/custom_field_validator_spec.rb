require 'spec_helper'
require 'ostruct'
require 'active_model'

RSpec.describe CustomFieldValidator do
  include JourneyTaskHelper
  class RequiredTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute3, :attribute4, :closed_status, :allow_string_param)
    validates(:attribute3, :attribute4, :custom_field => ({ :attribute3 => ({ :validatable_custom_fields => (proc do
      CustomFieldValidatorTestHelper.required_choices_validatable_custom_fields
    end), :drop_down_choices => (proc { CustomFieldValidatorTestHelper.dropdown_choices_by_field_name }), :nested_field_choices => (proc { CustomFieldValidatorTestHelper.nested_fields_choices_by_name }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }), :attribute4 => ({ :validatable_custom_fields => (proc do
      CustomFieldValidatorTestHelper.required_data_type_validatable_custom_fields
    end), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }) }))
    def initialize(params = {})
      super
      check_params_set(params[:attribute3]) if params[:attribute3].is_a?(Hash)
      check_params_set(params[:attribute4]) if params[:attribute4].is_a?(Hash)
      params.each { |key, value| instance_variable_set("@#{key}", value) }
    end
    def required_for_closure?
      (closed_status == true)
    end
  end
  class RequiredClosureTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute5, :attribute6, :closed_status, :allow_string_param)
    validates(:attribute5, :attribute6, :custom_field => ({ :attribute5 => ({ :validatable_custom_fields => (proc do
      CustomFieldValidatorTestHelper.required_closure_choices_validatable_custom_fields
    end), :drop_down_choices => (proc { CustomFieldValidatorTestHelper.dropdown_choices_by_field_name }), :nested_field_choices => (proc { CustomFieldValidatorTestHelper.nested_fields_choices_by_name }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }), :attribute6 => ({ :validatable_custom_fields => (proc do
      CustomFieldValidatorTestHelper.required_closure_data_type_validatable_custom_fields
    end), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }) }))
    def initialize(params = {})
      super
      check_params_set(params[:attribute5]) if params[:attribute5].is_a?(Hash)
      check_params_set(params[:attribute6]) if params[:attribute6].is_a?(Hash)
      params.each { |key, value| instance_variable_set("@#{key}", value) }
    end
    def required_for_closure?
      (closed_status == true)
    end
  end
  class CustomFieldTestValidator < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2, :closed_status, :allow_string_param)
    validates(:attribute1, :attribute2, :data_type => ({ :rules => (Hash), :allow_nil => true }), :custom_field => ({ :attribute1 => ({ :validatable_custom_fields => (proc { CustomFieldValidatorTestHelper.choices_validatable_custom_fields }), :drop_down_choices => (proc { CustomFieldValidatorTestHelper.dropdown_choices_by_field_name }), :nested_field_choices => (proc { CustomFieldValidatorTestHelper.nested_fields_choices_by_name }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }), :attribute2 => ({ :validatable_custom_fields => (proc { CustomFieldValidatorTestHelper.data_type_validatable_custom_fields }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }) }))
    def initialize(params = {})
      super
      check_params_set(params[:attribute1]) if params[:attribute1].is_a?(Hash)
      check_params_set(params[:attribute2]) if params[:attribute2].is_a?(Hash)
      params.each { |key, value| instance_variable_set("@#{key}", value) }
    end
    def required_for_closure?
      (closed_status == true)
    end
  end
  class TestInvalidTypeValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :closed_status, :allow_string_param)
    validates(:attribute1, :custom_field => ({ :attribute1 => ({ :validatable_custom_fields => ([CustomFieldValidatorTestHelper.new(:id => 14, :account_id => 1, :name => "second_1", :label => "second", :label_in_portal => "second", :description => nil, :active => true, :field_type => "junk_field", :position => 22, :required => false, :visible_in_portal => false, :editable_in_portal => false, :required_in_portal => false, :required_for_closure => false, :flexifield_def_entry_id => 4, :created_at => "2015-08-10 09:19:28", :updated_at => "2015-08-10 14:56:52", :field_options => nil, :default => false, :level => 2, :parent_id => 13, :prefered_ff_col => nil, :import_id => nil)]), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required }) }))
    def initialize(params = {})
      super
      check_params_set(params[:attribute1]) if params[:attribute1].is_a?(Hash)
      params.each { |key, value| instance_variable_set("@#{key}", value) }
    end
    def required_for_closure?
      (closed_status == true)
    end
  end
  class SectionFieldTestValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2, :closed_status, :allow_string_param, :ticket_type, :status, :priority)
    validates(:ticket_type, :custom_inclusion => ({ :in => (["Question", "Lead", "Problem"]) }))
    validates(:attribute1, :attribute2, :data_type => ({ :rules => (Hash), :allow_nil => true }), :custom_field => ({ :attribute1 => ({ :validatable_custom_fields => (proc { CustomFieldValidatorTestHelper.section_field_for_data_type }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required, :section_field_mapping => (proc do |x|
      CustomFieldValidatorTestHelper.section_field_parent_field_mapping_for_data_type
    end) }), :attribute2 => ({ :validatable_custom_fields => (proc { CustomFieldValidatorTestHelper.section_field_for_choices }), :drop_down_choices => (proc { CustomFieldValidatorTestHelper.dropdown_choices_by_field_name }), :nested_field_choices => (proc { CustomFieldValidatorTestHelper.nested_fields_choices_by_name }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required, :section_field_mapping => (proc do |x|
      CustomFieldValidatorTestHelper.section_field_parent_field_mapping_for_choices
    end) }) }))
    def initialize(params = {})
      params.each { |key, value| instance_variable_set("@#{key}", value) }
      check_params_set(params[:attribute1]) if params[:attribute1].is_a?(Hash)
      check_params_set(params[:attribute2]) if params[:attribute2].is_a?(Hash)
      super
    end
    def required_for_closure?
      (closed_status == true)
    end
  end
  class SectionFieldTestRequiredValidation < MockTestValidation
    include(ActiveModel::Validations)
    attr_accessor(:attribute1, :attribute2, :closed_status, :allow_string_param, :ticket_type, :status, :priority)
    validates(:ticket_type, :custom_inclusion => ({ :in => (["Question", "Lead", "Problem"]) }))
    validates(:attribute1, :attribute2, :data_type => ({ :rules => (Hash), :allow_nil => true }), :custom_field => ({ :attribute1 => ({ :validatable_custom_fields => (proc { CustomFieldValidatorTestHelper.section_field_for_data_type_required }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required, :section_field_mapping => (proc do |x|
      CustomFieldValidatorTestHelper.section_field_parent_field_mapping_for_data_type
    end) }), :attribute2 => ({ :validatable_custom_fields => (proc { CustomFieldValidatorTestHelper.section_field_for_choices_required }), :drop_down_choices => (proc { CustomFieldValidatorTestHelper.dropdown_choices_by_field_name }), :nested_field_choices => (proc { CustomFieldValidatorTestHelper.nested_fields_choices_by_name }), :required_based_on_status => (proc { |x| x.required_for_closure? }), :required_attribute => :required, :section_field_mapping => (proc do |x|
      CustomFieldValidatorTestHelper.section_field_parent_field_mapping_for_choices
    end) }) }))
    def initialize(params = {})
      params.each { |key, value| instance_variable_set("@#{key}", value) }
      check_params_set(params[:attribute1]) if params[:attribute1].is_a?(Hash)
      check_params_set(params[:attribute2]) if params[:attribute2].is_a?(Hash)
      super
    end
    def required_for_closure?
      (closed_status == true)
    end
  end
  before do
    @agent.make_current
    allow_any_instance_of(Account).to(receive(:id).and_return(1))
    allow_any_instance_of(Account).to(receive(:current).and_return(account))
  end
  it 'choices validatable fields valid' do
    allow_any_instance_of(CustomFieldValidator).to receive(:validate_si_fields_for_journeys).and_return(true)
    test = CustomFieldTestValidator.new(:attribute1 => ({ "country_1" => "Usa", "dropdown2_1" => "first11" }))
    expect(test.valid?).to(eq(true))
    expect(test.errors.empty?).to(eq(true))
  end

  describe '#lookup_options' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }
    let(:field) { double('Field', data_source: 5) }

    context 'when field.data_source is not in USER_LOOKUP_DATASOURCES' do
      it 'returns an empty hash' do
        allow(field).to receive(:data_source).and_return(1)
        expect(validator.send :lookup_options, field).to eq({})
      end
    end

    context 'when field.data_source is in USER_LOOKUP_DATASOURCES' do
      it 'returns { only_active: true } when @validation_context is :create' do
        validator.instance_variable_set(:@validation_context, :create)
        expect(validator.send :lookup_options, field).to eq({ only_active: true })
      end

      it 'returns { only_active: false } when @validation_context is nil' do
        validator.instance_variable_set(:@validation_context, nil)
        expect(validator.send :lookup_options, field).to eq({ only_active: false })
      end

      it 'returns { only_active: false } when @validation_context is not :create' do
        validator.instance_variable_set(:@validation_context, :update)
        expect(validator.send :lookup_options, field).to eq({ only_active: false })
      end
    end
  end

  describe '#call_method' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }
    let(:mock_record) { double('Record') }

    context 'when method_name is not a Symbol' do
      it 'returns nil' do
        expect(validator.send(:call_method, 'not_a_symbol', mock_record)).to be_nil
      end
    end

    context 'when record does not respond to method_name' do
      it 'returns nil' do
        expect(mock_record).to receive(:respond_to?).with(:non_existent_method).and_return(false)
        expect(validator.send(:call_method, :non_existent_method, mock_record)).to be_nil
      end
    end

    context 'when record responds to method_name' do
      it 'returns the result of record.send(method_name)' do
        allow(mock_record).to receive(:respond_to?).with(:valid_method).and_return(true)
        allow(mock_record).to receive(:valid_method).and_return('method result')

        expect(validator.send(:call_method, :valid_method, mock_record)).to eq('method result')
      end
    end
  end

  describe '#section_field?' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }

    context 'when @current_field is nil' do
      it 'returns false' do
        validator.instance_variable_set(:@current_field, nil)
        expect(validator.send(:section_field?)).to be_falsey
      end
    end

    context 'when @current_field does not respond to section_field?' do
      it 'returns false' do
        field = double('Field')
        allow(field).to receive(:respond_to?).with(:section_field?).and_return(false)
        validator.instance_variable_set(:@current_field, field)
        expect(validator.send(:section_field?)).to be_falsey
      end
    end

    context 'when @current_field responds to section_field? and returns true' do
      it 'returns true' do
        field = double('Field')
        allow(field).to receive(:respond_to?).with(:section_field?).and_return(true)
        allow(field).to receive(:section_field?).and_return(true)
        validator.instance_variable_set(:@current_field, field)
        expect(validator.send(:section_field?)).to eq(true)
      end
    end

    context 'when @current_field responds to section_field? and returns false' do
      it 'returns false' do
        field = double('Field')
        allow(field).to receive(:respond_to?).with(:section_field?).and_return(true)
        allow(field).to receive(:section_field?).and_return(false)
        validator.instance_variable_set(:@current_field, field)
        expect(validator.send(:section_field?)).to eq(false)
      end
    end
  end

  describe '#validate_si_fields_for_journeys' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }

    let(:additional_data) do
      {
        service_items: {
          cf_multi_select_dropdown: [
            {
              item_id: 1,
              custom_fields: {
                'cf_lookup' => User.first.id,
                'cf_multi_select_dropdown' => ['1']
               }
            }
          ]
        }
      }
    end

    before_all do
      popluate_service_item_field_data([:create_custom_lookup])
    end

    after(:all) do
      cleanup_service_item_field_data
    end

    it 'when additional data is nil' do
      expect(validator.send(:validate_si_fields_for_journeys, OpenStruct.new('user_id' => 1))).to(be(nil))
    end

    it 'when service item is not a hash - should not raise 5xx' do
      additional_data_si_empty = { service_items: [] }
      validator.send(:validate_si_fields_for_journeys,
        OpenStruct.new('additional_data' => additional_data_si_empty, 'item' => OpenStruct.new('user' => 1), 'errors' => ActiveModel::Errors.new(Object.new))
      )
    end

    it 'when service item is present' do
      validator.send(:validate_si_fields_for_journeys,
        OpenStruct.new('additional_data' => additional_data, 'item' => OpenStruct.new('user' => 1))
      )
    end

    it 'when service item is present - invalid ms value' do
      additional_data[:service_items][:cf_multi_select_dropdown][0][:custom_fields]['cf_multi_select_dropdown'] = ['invalid']
      validator.send(:validate_si_fields_for_journeys,
        OpenStruct.new('additional_data' => additional_data, 'item' => OpenStruct.new('user' => 1), 'errors' => ActiveModel::Errors.new(Object.new))
      )
    end

    it 'handle_journey_task_ms_lookup - when field is not multi lookup' do
      allow_any_instance_of(Itil::ItTaskFormField).to(receive(:multi_lookup_field?).and_return(false))
      validator.send(:handle_journey_task_ms_lookup,
        OpenStruct.new('task_parent_mod' => 'journey_task'), {}, 'ms_field', nil
      )
    end

    it 'handle_journey_task_ms_lookup - when task is not journey' do
      validator.send(:handle_journey_task_ms_lookup,
        OpenStruct.new('task_parent_mod' => 'ticket'), {}, 'ms_field', nil
      )
    end

    it 'validate_lookup_field - asset field for a journey task' do
      allow_any_instance_of(LookupFields::HandlerMethods).to(receive(:validate_lookup_field_value).and_return(true))
      allow_any_instance_of(Catalog::ItemFormField).to(receive(:data_source_label).and_return('assets'))
      validator.send(:validate_lookup_field,
        OpenStruct.new('task_parent_mod' => 'journey_task'), Catalog::Item.find_by(display_id: 1).fields.first, '1', nil
      )
    end

    it 'validate_lookup_field - asset field for a non journey task' do
      allow_any_instance_of(LookupFields::HandlerMethods).to(receive(:validate_lookup_field_value).and_return(true))
      allow_any_instance_of(Catalog::ItemFormField).to(receive(:data_source_label).and_return('assets'))
      allow_any_instance_of(Catalog::ItemFormField).to(receive(:field_options).and_return({}))
      validator.send(:validate_lookup_field,
        OpenStruct.new('task_parent_mod' => 'Itil::Problem'), Catalog::Item.find_by(display_id: 1).fields.first, '1', nil
      )
    end

    it 'validate_lookup_field - asset field for a journey task and a bo lookup' do
      allow_any_instance_of(LookupFields::HandlerMethods).to(receive(:validate_lookup_field_value).and_return(true))
      allow_any_instance_of(Catalog::ItemFormField).to(receive(:data_source_label).and_return('assets'))
      allow_any_instance_of(Catalog::ItemFormField).to(receive(:bo_lookup?).and_return(true))
      expect(validator).to receive(:validate_bo_lookup_field_value).and_return(true)
      expect(validator).to receive(:journey_task?).and_return(true).at_least(:once)
      validator.send(:validate_lookup_field,
        OpenStruct.new('task_parent_mod' => 'journey_task'), Catalog::Item.find_by(display_id: 1).fields.first, '1', nil
      )
    end

    context '#validate_bo_lookup_field_value' do
      let(:validator) { described_class.new(attributes: [:some_attribute]) }
      let(:field) { double('Field', field_options: { 'bo_id' => 123 }) }

      before do
        # Mock fetch_bo_display_ids_by_values to return a predictable array of hashes with :id keys
        allow(validator).to receive(:fetch_bo_display_ids_by_values).and_return([{ id: 1 }, { id: 2 }, { id: 3 }])
        allow(validator).to receive(:arrays_equal?).and_call_original
      end

      it 'returns true if value is nil' do
        expect(validator.send(:validate_bo_lookup_field_value, field, nil)).to eq(true)
        expect(validator).not_to have_received(:fetch_bo_display_ids_by_values)
      end

      it 'returns true if value matches the ids from fetch_bo_display_ids_by_values (array input)' do
        expect(validator.send(:validate_bo_lookup_field_value, field, [1, 2, 3])).to eq(true)
        expect(validator).to have_received(:fetch_bo_display_ids_by_values).with(field.field_options, [1, 2, 3])
      end

      it 'returns true if value matches the ids from fetch_bo_display_ids_by_values (comma string input)' do
        expect(validator.send(:validate_bo_lookup_field_value, field, '1,2,3')).to eq(true)
        expect(validator).to have_received(:fetch_bo_display_ids_by_values).with(field.field_options, [1, 2, 3])
      end

      it 'handles string with nil value' do
        expect(validator.send(:validate_bo_lookup_field_value, field, '')).to eq(false)
        expect(validator).not_to have_received(:fetch_bo_display_ids_by_values)
      end

      it 'returns false if value does not match the ids from fetch_bo_display_ids_by_values' do
        allow(validator).to receive(:fetch_bo_display_ids_by_values).and_return([{ id: 1 }, { id: 2 }])
        expect(validator.send(:validate_bo_lookup_field_value, field, [1, 2, 3])).to eq(false)
        expect(validator).to have_received(:fetch_bo_display_ids_by_values).with(field.field_options, [1, 2, 3])
      end

      it 'calls arrays_equal? with normalized value array and found ids' do
        allow(validator).to receive(:fetch_bo_display_ids_by_values).and_return([{ id: 1 }, { id: 2 }, { id: 3 }])
        expect(validator).to receive(:arrays_equal?).with([1, 2, 3], [1, 2, 3]).and_return(true)

        validator.send(:validate_bo_lookup_field_value, field, [1, 2, 3])
      end

      it 'converts string values to integers correctly' do
        allow(validator).to receive(:fetch_bo_display_ids_by_values).and_return([{ id: 1 }, { id: 2 }])
        expect(validator.send(:validate_bo_lookup_field_value, field, %w[1 2])).to eq(true)
        expect(validator).to have_received(:fetch_bo_display_ids_by_values).with(field.field_options, [1, 2])
      end
    end
  end

  describe '#validate_custom_attachment' do
    let(:validator) { described_class.new(attributes: [:attachment_field], is_required: false) }
    let(:mock_record) { double('Record') }

    context 'when field_value is nil' do
      before do
        allow(mock_record).to receive(:send).with(:attachment_field).and_return(nil)
        allow(mock_record).to receive(:errors).and_return(double('Errors'))
      end

      it 'returns early without adding validation errors' do
        allow_any_instance_of(DataTypeValidator).to receive(:validate)

        expect(mock_record.errors).not_to receive(:add)

        expect(Account).not_to receive(:current)

        validator.send(:validate_custom_attachment, mock_record, :attachment_field)
      end

      it 'does not validate attachment existence when field_value is nil' do
        allow_any_instance_of(DataTypeValidator).to receive(:validate)

        allow(mock_record).to receive(:send).with(:attachment_field).and_return(nil)

        attachment_relation = double('AttachmentRelation')
        allow(attachment_relation).to receive(:where).and_return(double('Query', count: 0))

        expect(Account).not_to receive(:current)

        validator.send(:validate_custom_attachment, mock_record, :attachment_field)
      end
    end

    context 'when field_value is not nil' do
      let(:attachment_ids) { [1, 2, 3] }
      let(:mock_account) { double('Account') }
      let(:mock_attachments) { double('Attachments') }
      let(:mock_query) { double('Query') }

      before do
        allow(mock_record).to receive(:send).with(:attachment_field).and_return(attachment_ids)
        allow(mock_record).to receive(:errors).and_return(double('Errors', add: nil))
        allow(Account).to receive(:current).and_return(mock_account)
        allow(mock_account).to receive(:itil_attachments).and_return(mock_attachments)
        allow(mock_attachments).to receive(:where).with(id: attachment_ids).and_return(mock_query)
        allow_any_instance_of(DataTypeValidator).to receive(:validate)
      end

      it 'validates attachment existence when field_value is present' do
        allow(mock_query).to receive(:count).and_return(3)

        expect(Account).to receive(:current)
        expect(mock_account).to receive(:itil_attachments)
        expect(mock_attachments).to receive(:where).with(id: attachment_ids)
        expect(mock_query).to receive(:count)

        validator.send(:validate_custom_attachment, mock_record, :attachment_field)
      end

      it 'adds error when not all attachment IDs exist' do
        allow(mock_query).to receive(:count).and_return(2)

        expect(mock_record.errors).to receive(:add).with(:attachment_field, :invalid_attachement_ids)

        validator.send(:validate_custom_attachment, mock_record, :attachment_field)
      end

      it 'does not add error when all attachment IDs exist' do
        allow(mock_query).to receive(:count).and_return(3)

        expect(mock_record.errors).not_to receive(:add)

        validator.send(:validate_custom_attachment, mock_record, :attachment_field)
      end
    end
  end

  describe 'business rule mandatory error exclusion for journey service item tasks' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }
    let(:catalog_item) { Catalog::Item.find_by(display_id: 1) }
    let(:mock_error_base) { Class.new { extend ActiveModel::Translation; def self.name; 'MockValidator'; end }.new }
    let(:mock_errors) { ActiveModel::Errors.new(mock_error_base) }

    let(:mock_validator) do
      obj = double('RequestItemsValidation')
      allow(obj).to receive(:errors).and_return(mock_errors)
      allow(obj).to receive(:valid?).and_return(false)
      allow(obj).to receive(:item_field_name_error).and_return(item_field_name_error)
      obj
    end

    let(:item_field_name_error) do
      {
        catalog_item.id.to_s => [
          { error_key: :cf_mandatory_field, error_value: :missing_field, field_name: 'cf_mandatory_field' },
          { error_key: :cf_blank_field, error_value: :blank, field_name: 'cf_blank_field' },
          { error_key: :cf_invalid_field, error_value: :invalid, field_name: 'cf_invalid_field' }
        ]
      }
    end

    describe '#exclude_si_mandatory_errors_with_br' do
      context 'when catalog item has active business rules' do
        before do
          business_rule = FactoryBot.build(
            :business_rule,
            rule_data: { 'action_data': { 'action': [] }, 'condition_data': { 'any': nil } },
            flags: 1, module_type: 2, form_type: 2, item_id: catalog_item.display_id
          )
          business_rule.save(validate: false)
        end

        it 'removes missing_field errors' do
          mock_errors.add(:cf_mandatory_field, 'is required')
          validator.send(:exclude_si_mandatory_errors_with_br, mock_validator, catalog_item)
          expect(mock_errors[:cf_mandatory_field]).to be_empty
        end

        it 'removes blank errors' do
          mock_errors.add(:cf_blank_field, 'is required')
          validator.send(:exclude_si_mandatory_errors_with_br, mock_validator, catalog_item)
          expect(mock_errors[:cf_blank_field]).to be_empty
        end

        it 'does not remove non-mandatory errors' do
          mock_errors.add(:cf_invalid_field, 'is not valid')
          validator.send(:exclude_si_mandatory_errors_with_br, mock_validator, catalog_item)
          expect(mock_errors[:cf_invalid_field]).not_to be_empty
        end
      end

      context 'when catalog item has no active business rules' do
        it 'does not remove any errors' do
          mock_errors.add(:cf_mandatory_field, 'is required')
          validator.send(:exclude_si_mandatory_errors_with_br, mock_validator, catalog_item)
          expect(mock_errors[:cf_mandatory_field]).not_to be_empty
        end
      end
    end

    describe 'validate_si_fields_for_journeys with si_br_present' do
      let(:service_items) do
        {
          cf_service_field: [
            { item_id: catalog_item.display_id, custom_fields: { 'cf_mandatory_field' => '' } }
          ]
        }
      end
      let(:additional_data) { { service_items: service_items } }
      let(:record) do
        OpenStruct.new(
          'additional_data' => additional_data,
          'item' => OpenStruct.new('user' => 1),
          'errors' => ActiveModel::Errors.new(Object.new)
        )
      end

      before do
        allow(Catalog::RequestItemsValidation).to receive(:new).and_return(mock_validator)
        allow(Catalog::Item).to receive(:find_by).and_return(catalog_item)
        allow(catalog_item).to receive(:fields).and_return([])
      end

      it 'excludes mandatory errors when si_br_present is true' do
        business_rule = FactoryBot.build(
          :business_rule,
          rule_data: { 'action_data': { 'action': [] }, 'condition_data': { 'any': nil } },
          flags: 1, module_type: 2, form_type: 2, item_id: catalog_item.display_id
        )
        business_rule.save(validate: false)
        RequestStore.store[:si_br_present] = true
        mock_errors.add(:cf_mandatory_field, 'is required')
        validator.send(:validate_si_fields_for_journeys, record)
        expect(record.errors).to be_empty
        RequestStore.delete(:si_br_present)
      end

      it 'adds errors to record when si_br_present is false' do
        RequestStore.store[:si_br_present] = false
        mock_errors.add(:cf_mandatory_field, 'is required')
        validator.send(:validate_si_fields_for_journeys, record)
        expect(record.errors).not_to be_empty
        RequestStore.delete(:si_br_present)
      end

      it 'does not call exclude_si_mandatory_errors_with_br when no errors' do
        RequestStore.store[:si_br_present] = true
        expect(validator).not_to receive(:exclude_si_mandatory_errors_with_br)
        validator.send(:validate_si_fields_for_journeys, record)
        expect(record.errors).to be_empty
        RequestStore.delete(:si_br_present)
      end
    end
  end

  describe '#validate_lookup_field and WorkspaceStrategies::Helpers::Lookup integration' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }
    let(:field_options) { {} }
    let(:field) do
      double('Field',
             name: 'custom_location_1',
             data_source_label: 'locations',
             field_options: field_options,
             bo_lookup?: false)
    end
    let(:record) do
      OpenStruct.new(
        task_parent_mod: 'ticket',
        workspace_id: 5,
        module_type: 'ticket',
        errors: ActiveModel::Errors.new(Object.new)
      )
    end

    before do
      allow(validator).to receive(:validate_lookup_field_value).and_return(true)
      allow(validator).to receive(:lookup_options).and_return({})
    end

    context 'in ITSM mode (real call - itsm_handle_custom_field_conditions is a no-op)' do
      it 'does not modify field conditions' do
        field_options_copy = {}
        field_double = double('Field',
                              name: 'custom_location_1',
                              data_source_label: 'locations',
                              field_options: field_options_copy,
                              bo_lookup?: false)
        allow(field_double).to receive(:dup).and_return(field_double)

        validator.send(:validate_lookup_field, record, field_double, nil, {})

        expect(field_options_copy['conditions']).to be_nil
      end
    end

    # These tests intentionally call the real msp_handle_custom_field_conditions
    # (no mock on WorkspaceStrategies::Helpers::Lookup.fetch) so that
    # LookupFields::Constants::MSP_LOCAL_DATA_SOURCES and LOOKUP_USER_DATA_SOURCES
    # are exercised and covered through actual usage.
    context 'in MSP mode', account_mode: :msp do
      let(:msp_record) do
        OpenStruct.new(
          task_parent_mod: 'ticket',
          workspace_id: 3,
          module_type: 'ticket',
          errors: ActiveModel::Errors.new(Object.new)
        )
      end

      before do
        allow(validator).to receive(:validate_lookup_field_value).and_return(true)
        allow(validator).to receive(:lookup_options).and_return({})
      end

      it 'injects workspace_id condition for MSP_LOCAL_DATA_SOURCES like locations' do
        msp_field_options = {}
        msp_field = double('Field',
                           name: 'custom_location_msp',
                           data_source_label: 'locations',
                           field_options: msp_field_options,
                           bo_lookup?: false)
        allow(msp_field).to receive(:dup).and_return(msp_field)

        validator.send(:validate_lookup_field, msp_record, msp_field, nil, {})

        expect(msp_field_options['conditions']).to include(
          { 'name' => 'workspace_id', 'operator' => 'is', 'value' => 3 }
        )
      end

      it 'injects belongs_to_workspace_ids for LOOKUP_USER_DATA_SOURCES like requesters' do
        requester_field_options = {}
        requester_field = double('Field',
                                 name: 'custom_requester_msp',
                                 data_source_label: 'requesters',
                                 field_options: requester_field_options,
                                 bo_lookup?: false)
        allow(requester_field).to receive(:dup).and_return(requester_field)

        validator.send(:validate_lookup_field, msp_record, requester_field, nil, {})

        expect(requester_field_options['conditions']).to include(
          { 'name' => 'belongs_to_workspace_ids', 'operator' => 'is', 'value' => 3 }
        )
      end

      it 'does not inject conditions for data sources outside MSP_LOCAL_DATA_SOURCES like agents' do
        agents_field_options = {}
        agents_field = double('Field',
                              name: 'custom_agent_msp',
                              data_source_label: 'agents',
                              field_options: agents_field_options,
                              bo_lookup?: false)
        allow(agents_field).to receive(:dup).and_return(agents_field)

        validator.send(:validate_lookup_field, msp_record, agents_field, nil, {})

        expect(agents_field_options['conditions']).to be_nil
      end
    end

    context 'when lookup validation fails' do
      it 'adds an invalid_value error to the record' do
        allow(field).to receive(:dup).and_return(field)
        allow(WorkspaceStrategies::Helpers::Lookup).to receive(:fetch)
        allow(validator).to receive(:validate_lookup_field_value).and_return(false)

        record_with_errors = OpenStruct.new(
          task_parent_mod: 'ticket',
          workspace_id: 5,
          module_type: 'ticket',
          errors: ActiveModel::Errors.new(Object.new)
        )
        # Use a real field name so errors#add works
        allow(field).to receive(:name).and_return('custom_location_1')

        validator.send(:validate_lookup_field, record_with_errors, field, '999', {})

        expect(record_with_errors.errors['custom_location_1']).to include(
          I18n.t('validation.invalid_value')
        )
      end
    end
  end

  describe '#validate_bo_multi_select_lookup_limit' do
    let(:validator) { described_class.new(attributes: [:some_attribute]) }
    let(:mock_error_base) { Class.new { extend ActiveModel::Translation; def self.name; 'MockRecord'; end }.new }
    let(:mock_errors) { ActiveModel::Errors.new(mock_error_base) }
    let(:field) do
      f = double('Field', name: 'msf_circuit_id')
      allow(f).to receive(:bo_lookup?).and_return(true)
      f
    end
    let(:record) { OpenStruct.new(errors: mock_errors) }

    context 'when value is nil' do
      it 'returns early without adding an error' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, nil)
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end
    end

    context 'when field is not a BO lookup' do
      it 'returns early without adding an error' do
        non_bo_field = double('Field', name: 'msf_circuit_id')
        allow(non_bo_field).to receive(:bo_lookup?).and_return(false)
        validator.send(:validate_bo_multi_select_lookup_limit, record, non_bo_field, (1..51).to_a)
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end
    end

    context 'when value is not an Array' do
      it 'returns early for a single integer value' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, 42)
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end

      it 'returns early for a string value' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, '1,2,3')
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end
    end

    context 'when value is an empty array' do
      it 'does not add an error' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, [])
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end
    end

    context 'when value count is within limit' do
      it 'does not add an error for a small number of values' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, (1..10).to_a)
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end

      it 'does not add an error for exactly 50 values' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, (1..50).to_a)
        expect(mock_errors[:msf_circuit_id]).to be_empty
      end
    end

    context 'when value count exceeds limit' do
      let(:expected_message) do
        I18n.t('validation.multi_select_lookup_limit_exceeded',
               field_name: 'msf_circuit_id',
               limit: Itil::BusinessObject::BoConstants::BO_MULTI_SELECT_MAX_VALUES)
      end

      it 'adds limit exceeded error when more than 50 BO multi-select values are submitted' do
        validator.send(:validate_bo_multi_select_lookup_limit, record, field, (1..51).to_a)
        expect(mock_errors[:msf_circuit_id].first).to eq(expected_message)
      end

      it 'uses field_display_name when field responds to it' do
        field_with_display = OpenStruct.new(name: 'msf_circuit_id', field_display_name: 'Circuit ID')
        allow(field_with_display).to receive(:bo_lookup?).and_return(true)

        validator.send(:validate_bo_multi_select_lookup_limit, record, field_with_display, (1..51).to_a)
        display_message = I18n.t('validation.multi_select_lookup_limit_exceeded',
                                 field_name: 'Circuit ID',
                                 limit: Itil::BusinessObject::BoConstants::BO_MULTI_SELECT_MAX_VALUES)
        expect(mock_errors[:msf_circuit_id].first).to eq(display_message)
      end

      it 'falls back to field.name when field does not respond to field_display_name' do
        plain_field = OpenStruct.new(name: 'msf_plain_field')
        allow(plain_field).to receive(:bo_lookup?).and_return(true)

        validator.send(:validate_bo_multi_select_lookup_limit, record, plain_field, (1..51).to_a)
        name_message = I18n.t('validation.multi_select_lookup_limit_exceeded',
                              field_name: 'msf_plain_field',
                              limit: Itil::BusinessObject::BoConstants::BO_MULTI_SELECT_MAX_VALUES)
        expect(mock_errors[:msf_plain_field].first).to eq(name_message)
      end
    end

    it 'does not add an error when validate_lookup_field is used outside ticket/change lookup flow' do
      expect(validator).not_to receive(:validate_bo_multi_select_lookup_limit)
      allow(validator).to receive(:journey_task?).and_return(true)
      allow(validator).to receive(:validate_bo_lookup_field_value).and_return(true)
      allow(field).to receive(:dup).and_return(field)
      allow(field).to receive(:data_source_label).and_return('bo_123')
      allow(field).to receive(:field_options).and_return({})
      validator.send(:validate_lookup_field, record, field, (1..51).to_a, {})
      expect(mock_errors[:msf_circuit_id]).to be_empty
    end
  end
end
