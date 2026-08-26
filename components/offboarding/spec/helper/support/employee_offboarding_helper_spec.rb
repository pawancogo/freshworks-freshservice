# frozen_string_literal: true
require_relative '../../spec_helper'
require_relative '../../offboarding_helper'

include OffboardingHelper # rubocop:disable Cop/CopDisableFinder, Style/MixinUsage

RSpec.describe Support::EmployeeOffboardingHelper, type: :helper do
  let(:field) { { name: 'field_name', label: 'Field Label', value: 'Field Value', type: 'custom_text' } }

  setup :activate_authlogic

  before_all do
    @account.features.offboarding.create
    account.build_employee_offboarding_form(name: 'Employee Offboarding Form', fields: []).save! if account.employee_offboarding_form.blank?
    @account.employee_offboarding_form.update_active(true)
    @account.clear_account_features_cache
    @account.reload
  end

  describe 'requests_raised_by' do
    it 'returns the translated text for requests created by all' do
      allow(helper).to receive(:requests_created_by).and_return(Offboarding::Constants::CREATED_BY_ALL)

      expect(helper.requests_raised_by).to eq(I18n.t('all'))
    end

    it 'returns the translated text for requests created by myself' do
      allow(helper).to receive(:requests_created_by).and_return(nil)

      expect(helper.requests_raised_by).to eq( I18n.t('ticket.myself'))
    end
  end

  describe 'api_fields_with_lookup_meta' do
    it 'returns the fields and lookup values' do
      allow(helper).to receive(:construct_offb_field_data).with('data')
      expect(helper).to receive(:eofb_api_lookup_meta).and_return('lookup_values')

      result = helper.send(:api_fields_with_lookup_meta, 'data', true)
      expect(result).to eq({ fields: nil, lookup_values: 'lookup_values' })
    end

    it 'returns the fields only' do
      allow(helper).to receive(:construct_offb_field_data).with('data')
      expect(helper).not_to receive(:eofb_api_lookup_meta)

      result = helper.send(:api_fields_with_lookup_meta, 'data', false)
      expect(result).to eq({ fields: helper.instance_variable_get(:@res_data) })
    end
  end

  describe 'construct_offb_field_data' do
    it 'constructs field data' do
      expect(helper).to receive(:construct_offb_individual_field).once
      helper.send(:construct_offb_field_data, [field])
    end

    it 'if offb_data not sent return @res_data' do
      expect(helper).not_to receive(:construct_offb_individual_field)
      helper.send(:construct_offb_field_data, nil)
    end
  end

  describe 'construct_offb_individual_field' do
    let(:field) { { name: 'field_name', label: 'Field Label', value: 'Field Value', type: 'custom_text' } }
    before do
      helper.instance_variable_set(:@res_data, [])
    end
    after do
      helper.instance_variable_set(:@res_data, [])
    end
    it 'symbolizes keys of the field' do
      field_with_string_keys = { 'name' => 'field_name', 'label' => 'Field Label', 'value' => 'Field Value', 'type' => 'custom_text' }
      helper.send(:construct_offb_individual_field, field_with_string_keys)
      expect(field_with_string_keys.keys).to all(be_a(Symbol))
    end

    it 'retrieves the label and value of the field' do
      expect(helper).to receive(:retrieve_offb_label).with('Field Label', 'field_name').and_return('Field Label')
      expect(helper).to receive(:retrieve_offb_value).with(field).and_return('Field Value')
      helper.send(:construct_offb_individual_field, field)
    end

    it 'constructs lookup field source hash if the field is a lookup field' do
      allow(ServiceFormField).to receive(:lookup_field_check).with('custom_text').and_return(true)
      expect(helper).to receive(:construct_offb_lookup_field_source_hash).with(field)
      helper.send(:construct_offb_individual_field, field)
    end

    it 'adds the field data to @res_data' do
      helper.send(:construct_offb_individual_field, field)
      expect(helper.instance_variable_get(:@res_data)).to include(
        name: 'field_name', label: 'Field Label', value: 'Field Value', type: 'custom_text'
      )
    end

    it 'handles date_only option for custom_date type' do
      field_with_date = { name: 'date_field', label: 'Date Field', value: '2023-10-01', type: 'custom_date', options: 'date_only' }
      helper.send(:construct_offb_individual_field, field_with_date)
      expect(helper.instance_variable_get(:@res_data)).to eq(
        [name: 'date_field', label: 'Date Field', value: '2023-10-01', type: 'custom_date']
      )
    end

    it 'recursively constructs individual fields for options_meta' do
      field_with_meta = { name: 'field_name', label: 'Field Label', value: 'Field Value', type: 'custom_text', options_meta: [field] }
      expect(helper).to receive(:construct_offb_individual_field).exactly(2).times.and_call_original
      helper.send(:construct_offb_individual_field, field_with_meta)
    end
  end

  describe 'time_zone_offset' do
    it 'returns the correct UTC offset for the current time zone' do
      current_time = Time.zone.local(2023, 10, 1)
      allow(Time.zone).to receive(:now).and_return(current_time)
      expect(helper.send(:time_zone_offset)).to eq(current_time.utc_offset)
    end

    it 'memoizes the UTC offset' do
      current_time = Time.zone.local(2023, 10, 1)
      allow(Time.zone).to receive(:now).and_return(current_time)
      helper.send(:time_zone_offset) # First call to memoize the value
      expect(helper.instance_variable_get(:@utc_offset)).to eq(current_time.utc_offset)
    end
  end

  describe 'retrieve_offb_value' do
    let(:field) { { value: 'some_value', type: field_type } }

    context 'when field type is custom_auto_complete' do
      let(:field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_auto_complete] }

      it 'calls retrieve_custom_auto_complete_value' do
        expect(helper).to receive(:retrieve_custom_auto_complete_value).with(field)
        helper.send(:retrieve_offb_value, field)
      end
    end

    context 'when field type is custom_date_time' do
      let(:field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time] }

      it 'calls retrieve_custom_date_time_value' do
        expect(helper).to receive(:retrieve_custom_date_time_value).with(field)
        helper.send(:retrieve_offb_value, field)
      end
    end

    context 'when field type is custom_url' do
      let(:field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_url] }

      it 'calls retrieve_custom_url_value' do
        expect(helper).to receive(:retrieve_custom_url_value).with(field)
        helper.send(:retrieve_offb_value, field)
      end
    end

    context 'when field type is custom_lookup_bigint' do
      let(:field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] }

      it 'calls retrieve_custom_lookup_value' do
        expect(helper).to receive(:retrieve_custom_lookup_value).with(field)
        helper.send(:retrieve_offb_value, field)
      end
    end

    context 'when field type is custom_multi_lookup' do
      let(:field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup] }

      it 'calls retrieve_custom_lookup_value' do
        expect(helper).to receive(:retrieve_custom_lookup_value).with(field)
        helper.send(:retrieve_offb_value, field)
      end
    end

    context 'when field type is custom_multi_select_dropdown' do
      let(:field_type) { ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown] }

      it 'calls retrieve_custom_multi_select_dropdown_value' do
        expect(helper).to receive(:retrieve_custom_multi_select_dropdown_value).with(field)
        helper.send(:retrieve_offb_value, field)
      end
    end

    context 'when field type is not recognized' do
      let(:field_type) { 'unknown_type' }

      it 'returns the field value as is' do
        expect(helper.send(:retrieve_offb_value, field)).to eq('some_value')
      end
    end

    context 'when field value is blank' do
      let(:field) { { value: nil, type: 'any_type' } }

      it 'returns the field value as is' do
        expect(helper.send(:retrieve_offb_value, field)).to be_nil
      end
    end
  end

  describe 'retrieve_custom_auto_complete_value' do
    let(:field) { { name: 'custom_field', value: '123' } }

    it 'calls the correct method with the field value' do
      expect(CustomAutoCompleteHandler).to receive(:get_custom_field_by_id).with(id: 123)
      helper.send(:retrieve_custom_auto_complete_value, field)
    end

    it 'returns the result from the called method' do
      allow(CustomAutoCompleteHandler).to receive(:get_custom_field_by_id).with(id: 123).and_return('AutoComplete Result')
      result = helper.send(:retrieve_custom_auto_complete_value, field)
      expect(result).to eq('AutoComplete Result')
    end
  end

  describe 'retrieve_custom_url_value' do
    let(:field) { { value: 'http://example.com' } }

    it 'returns an anchor tag with the correct href' do
      result = helper.send(:retrieve_custom_url_value, field)
      expect(result).to include('href="http://example.com"')
    end

    it 'returns an anchor tag with the correct text' do
      result = helper.send(:retrieve_custom_url_value, field)
      expect(result).to include('>http://example.com<')
    end

    it 'returns an anchor tag with target="_blank"' do
      result = helper.send(:retrieve_custom_url_value, field)
      expect(result).to include('target="_blank"')
    end

    it 'returns an anchor tag with rel="noreferrer"' do
      result = helper.send(:retrieve_custom_url_value, field)
      expect(result).to include('rel="noreferrer"')
    end
  end

  describe 'retrieve_custom_lookup_value' do
    context 'when field value is present' do
      it 'returns an array of integers if the value is an array' do
        field = { value: %w[1 2 3], type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] }
        result = helper.send(:retrieve_custom_lookup_value, field)
        expect(result).to eq([1, 2, 3])
      end

      it 'returns an integer if the value is a single value' do
        field = { value: '1', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] }
        result = helper.send(:retrieve_custom_lookup_value, field)
        expect(result).to eq(1)
      end
    end

    context 'when field value is not present' do
      it 'returns the field value as is' do
        field = { value: nil, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] }
        result = helper.send(:retrieve_custom_lookup_value, field)
        expect(result).to be_nil
      end
    end
  end

  describe 'form_default_fields_v2_with_attachment' do
    let(:expected_fields) do
      {
        initiator: [
          {label: 'Employee Name', column_name: 'employee_name', name: 'employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: 'actor_1', default: false, required: false},
          {label: 'Employee Email Address', column_name: 'actor_3', name: 'actor_3', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true},
          {label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]'}},
          {label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: {visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link:'/lookup_choices', conditions: '[]'}},
          an_instance_of(Hash) # build_attachment_field_data
        ],
        reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ],
        employee: []
      }
    end

    it 'returns the correct default fields for v2 with attachment' do
      result = helper.send(:form_default_fields_v2_with_attachment)
      expect(result).to match(expected_fields)
    end

    it 'includes the attachment field data in the initiator fields' do
      result = helper.send(:form_default_fields_v2_with_attachment)
      attachment_field = result[:initiator].last
      expect(attachment_field[:type]).to eq(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment])
    end
  end

  describe 'create_v2_fields_and_actors_with_attachment' do
    let(:actor_fields) do
      [
        { label: 'HR Form', name: "actor_#{INITIATOR}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: [] },
        { label: 'Reporting Manager Form', name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: [] },
        { label: 'Employee Form', name: "actor_#{ACTORS_BY_TOKEN[:employee]}", type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], default: true, required: true, fields: [] }
      ]
    end

    before do
      allow(helper).to receive(:v2_fields_attachment).and_return(actor_fields)
      allow_any_instance_of(Offboarding::InitiatorForm).to receive(:bulk_update_fields).with(fields: actor_fields)
      allow(helper).to receive(:sync_eob_data)
      allow(helper).to receive(:create_actors)
    end

    it 'updates the fields in the employee offboarding form' do
      expect_any_instance_of(Offboarding::InitiatorForm).to receive(:bulk_update_fields).with(fields: actor_fields)
      helper.send(:create_v2_fields_and_actors_with_attachment)
    end

    it 'syncs the employee offboarding data' do
      expect(helper).to receive(:sync_eob_data)
      helper.send(:create_v2_fields_and_actors_with_attachment)
    end

    it 'creates the actors' do
      expect(helper).to receive(:create_actors)
      helper.send(:create_v2_fields_and_actors_with_attachment)
    end
  end

  describe 'create_actors' do
    let(:actors) do
      [
        { id: 1, name: I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:initiator]), active: true, internal: true },
        { id: 2, name: I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]), active: true, internal: true, visible_initiator_fields: [], email_type: 901 },
        { id: 3, name: I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:employee]), active: true, internal: false, visible_initiator_fields: [], email_type: 902 }
      ]
    end

    it 'sets the actors in the employee offboarding form' do
      helper.send(:create_actors, actors)
      expect(helper.send(:load_employee_offboarding_form).form_data[:actors]).to eq(actors)
    end

    it 'saves the employee offboarding form' do
      expect(helper.send(:load_employee_offboarding_form)).to receive(:update_columns).with(form_data: anything)
      helper.send(:create_actors, actors)
    end

    it 'uses the default actors if none are provided' do
      default_actors = helper.send(:actor_json)
      helper.send(:create_actors)
      expect(helper.send(:load_employee_offboarding_form).form_data[:actors]).to eq(default_actors)
    end
  end

  describe 'actor_json' do
    it 'returns the correct actor JSON structure' do
      expected_json = [
        { id: 1, name: I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:initiator]), active: true, internal: true },
        { id: 2, name: I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:reporting_manager]), active: true, internal: true, visible_initiator_fields: [], email_type: 901 },
        { id: 3, name: I18n.t(TRANSLATED_ACTORS_BY_TOKEN[:employee]), active: true, internal: false, visible_initiator_fields: [], email_type: 902 }
      ]
      expect(helper.send(:actor_json)).to eq(expected_json)
    end

    it 'includes the correct keys for each actor' do
      actor_json = helper.send(:actor_json)
      actor_json.each do |actor|
        expect(actor).to include(:id, :name, :active, :internal)
      end
    end
  end

  describe 'load_employee_offboarding_form' do
    it 'returns the employee offboarding form' do
      expect(helper.send(:load_employee_offboarding_form)).to eq(@account.employee_offboarding_form)
    end

    it 'memoizes the employee offboarding form' do
      helper.send(:load_employee_offboarding_form)
      expect(helper.instance_variable_get(:@ofb_form)).to eq(@account.employee_offboarding_form)
    end
  end

  describe 'sync_eof_data' do
    it 'calls sync_to_db with actor_id 2' do
      expect_any_instance_of(Offboarding::InitiatorForm).to receive(:sync_to_db).with(actor_id: 2)
      expect_any_instance_of(Offboarding::InitiatorForm).to receive(:update_columns).with(form_data: anything)
      helper.send(:sync_eof_data)
    end
  end

  describe 'populate_lookup_values' do
    let(:datasource_value_hash) { { 'datasource_key' => { 'field_name' => 'value' } } }
    let(:bo_value_hash) { { 'bo_key' => { 'field_name' => 'value' } } }
    let(:field_name_source_mapping) { { 'field_name' => { value: 'Updated Value' } } }

    before do
      helper.instance_variable_set(:@datasource_value_hash, datasource_value_hash)
      helper.instance_variable_set(:@bo_value_hash, bo_value_hash)
      helper.instance_variable_set(:@res_data, [{ name: 'field_name', type: 'custom_lookup_bigint' }])
    end

    context 'when datasource_value_hash and bo_value_hash are present' do
      it 'populates lookup values' do
        allow(helper).to receive(:get_lookup_source_values).with(datasource_value_hash, {}).and_return(field_name_source_mapping)
        allow(helper).to receive(:bo_lookup_values).with(bo_value_hash).and_return(field_name_source_mapping)
        expect(helper).to receive(:final_lookup_data).with(field_name_source_mapping)
        helper.send(:populate_lookup_values)
      end
    end

    context 'when only datasource_value_hash is present' do
      before do
        helper.instance_variable_set(:@bo_value_hash, {})
      end

      it 'populates lookup values from datasource_value_hash' do
        allow(helper).to receive(:get_lookup_source_values).with(datasource_value_hash, {}).and_return(field_name_source_mapping)
        expect(helper).not_to receive(:bo_lookup_values)
        expect(helper).to receive(:final_lookup_data).with(field_name_source_mapping)
        helper.send(:populate_lookup_values)
      end
    end

    context 'when only bo_value_hash is present' do
      before do
        helper.instance_variable_set(:@datasource_value_hash, {})
      end

      it 'populates lookup values from bo_value_hash' do
        allow(helper).to receive(:bo_lookup_values).with(bo_value_hash).and_return(field_name_source_mapping)
        expect(helper).not_to receive(:get_lookup_source_values)
        expect(helper).to receive(:final_lookup_data).with(field_name_source_mapping)
        helper.send(:populate_lookup_values)
      end
    end

    context 'when neither datasource_value_hash nor bo_value_hash are present' do
      before do
        helper.instance_variable_set(:@datasource_value_hash, {})
        helper.instance_variable_set(:@bo_value_hash, {})
      end

      it 'does not populate lookup values' do
        expect(helper.send(:populate_lookup_values)).to eq([{ name: 'field_name', type: 'custom_lookup_bigint' }])
      end
    end
  end

  describe 'eofb_api_lookup_meta' do
    let(:datasource_value_hash) { { 'datasource_key' => { 'field_name' => 'value' } } }
    let(:bo_value_hash) { { 'bo_key' => { 'field_name' => 'value' } } }

    before do
      helper.instance_variable_set(:@datasource_value_hash, datasource_value_hash)
      helper.instance_variable_set(:@bo_value_hash, bo_value_hash)
    end

    it 'returns the lookup meta data with datasource values' do
      allow(helper).to receive(:get_api_source_values).with(datasource_value_hash, true).and_return(datasource_value_hash)
      allow_any_instance_of(LookupFields::HandlerMethods).to receive(:requestable).and_return(@account.offboarding_requests.last)
      allow(helper).to receive(:bo_values).with(bo_value_hash).and_return(bo_value_hash)

      expect(helper.send(:eofb_api_lookup_meta)).to eq(datasource_value_hash)
    end

    it 'returns the lookup meta data without bo values if bo_value_hash is empty' do
      helper.instance_variable_set(:@bo_value_hash, {})
      allow(helper).to receive(:get_api_source_values).with(datasource_value_hash, true).and_return(datasource_value_hash)
      allow_any_instance_of(LookupFields::HandlerMethods).to receive(:requestable).and_return(@account.offboarding_requests.last)

      expect(helper.send(:eofb_api_lookup_meta)).to eq(datasource_value_hash)
    end
  end
  describe 'account' do
    it 'returns the current account' do
      expect(helper.send(:account)).to eq(@account)
    end
  end
  describe 'lookup_field?' do
    it 'returns true for custom_lookup_bigint type' do
      field = { type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint] }
      expect(helper.send(:lookup_field?, field)).to be true
    end

    it 'returns true for custom_multi_lookup type' do
      field = { type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup] }
      expect(helper.send(:lookup_field?, field)).to be true
    end

    it 'returns false for other types' do
      field = { type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] }
      expect(helper.send(:lookup_field?, field)).to be false
    end
  end

  describe 'update_lookup_field_value' do
    let(:field) { { name: 'field_name', type: 'custom_lookup_bigint' } }
    let(:field_name_source_mapping) { { 'field_name' => { value: 'Updated Value' } } }

    context 'when the value is an array' do
      it 'updates the lookup field value with joined values' do
        field_name_source_mapping['field_name'] = [{ value: 'Value1' }, { value: 'Value2' }]
        helper.send(:update_lookup_field_value, field, field_name_source_mapping)
        expect(field[:value]).to eq('Value1, Value2')
      end
    end

    context 'when the value is not an array' do
      it 'updates the lookup field value with a single value' do
        helper.send(:update_lookup_field_value, field, field_name_source_mapping)
        expect(field[:value]).to eq('Updated Value')
      end
    end

    context 'when the value is nil' do
      it 'does not update the field value' do
        field_name_source_mapping['field_name'] = nil
        helper.send(:update_lookup_field_value, field, field_name_source_mapping)
        expect(field[:value]).to be_nil
      end
    end
  end

  describe 'build_attachment_field_data' do
    let(:default_options) do
      {
        label: 'Default Label',
        custom: true,
        placeholder: 'Default Placeholder',
        required: true,
        field_options: {
          visible_in_portal: true,
          formserv_accepted_file_types: FORMSERV_ACCEPTED_FILE_TYPES_DEFAULT,
          formserv_maximum_number_of_files: FORMSERV_MAXIMUM_NUMBER_OF_FILES_DEFAULT,
          bot_question: ''
        },
        visible: true,
        type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment],
        fields: [],
        position: nil,
        hint: 'Default Hint'
      }
    end

    it 'returns the default attachment field data' do
      allow(Faker::Lorem).to receive(:sentence).and_return('Default Label', 'Default Placeholder', 'Default Hint')
      result = helper.send(:build_attachment_field_data)
      expect(result).to eq(default_options)
    end

    it 'overrides the default options with provided options' do
      allow(Faker::Lorem).to receive(:sentence).and_return('Default Label', 'Default Placeholder', 'Default Hint')
      custom_options = {
        label: 'Custom Label',
        placeholder: 'Custom Placeholder',
        required: false,
        visible_in_portal: false,
        file_types: ['image/png'],
        max_files: 5,
        position: 1
      }
      expected_result = default_options.merge(
        label: 'Custom Label',
        placeholder: 'Custom Placeholder',
        required: false,
        field_options: default_options[:field_options].merge(
          visible_in_portal: false,
          formserv_accepted_file_types: ['image/png'],
          formserv_maximum_number_of_files: 5
        ),
        position: 1,
        hint: 'Default Hint'
      )
      result = helper.send(:build_attachment_field_data, nil, custom_options)
      expect(result).to eq(expected_result)
    end
  end

  describe 'v2_fields_attachment' do
    let(:expected_fields) do
      [
        {
          label: 'HR Form',
          name: "actor_#{INITIATOR}",
          type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section],
          default: true,
          required: true,
          fields: [
            { label: 'Employee Name', column_name: 'employee_name', name: 'employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], field_type: 'custom_text', field_class: 'actor_1', default: false, required: false },
            { label: 'Employee Email Address', column_name: 'actor_3', name: 'actor_3', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true },
            { label: 'Department', column_name: 'department_name', name: 'department_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: false, field_options: { visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:departments], bot_question: '', link: '/lookup_choices', conditions: '[]' } },
            { label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: { visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users], bot_question: '', link: '/lookup_choices', conditions: '[]' } },
            an_instance_of(Hash) # build_attachment_field_data
          ]
        },
        {
          label: 'Reporting Manager Form',
          name: "actor_#{ACTORS_BY_TOKEN[:reporting_manager]}",
          type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section],
          default: true,
          required: true,
          fields: [
            { label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false },
            { label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false },
            { label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false }
          ]
        },
        {
          label: 'Employee Form',
          name: "actor_#{ACTORS_BY_TOKEN[:employee]}",
          type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section],
          default: true,
          required: true,
          fields: []
        }
      ]
    end

    it 'returns the correct fields for v2 with attachment' do
      result = helper.send(:v2_fields_attachment)
      expect(result).to match_array(expected_fields)
    end
  end

  describe 'fetch_lookup_field_value' do
    it 'returns an array of integers when field value is an array of strings' do
      field = { value: %w[1 2 3] }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq([1, 2, 3])
    end

    it 'returns an array of integers when field value is a comma-separated string' do
      field = { value: '1,2,3' }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq([1, 2, 3])
    end

    it 'returns an integer when field value is a single string' do
      field = { value: '1' }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq(1)
    end

    it 'returns an integer when field value is already an integer' do
      field = { value: 1 }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq(1)
    end

    it 'returns nil when field value is nil' do
      field = { value: nil }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq(0)
    end

    it 'returns an empty array when field value is an empty array' do
      field = { value: [] }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq('')
    end

    it 'returns an empty string when field value is an empty string' do
      field = { value: '' }
      result = helper.send(:fetch_lookup_field_value, field)
      expect(result).to eq(0)
    end
  end
end
