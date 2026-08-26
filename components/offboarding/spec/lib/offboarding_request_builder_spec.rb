# frozen_string_literal: true
require_relative '../offboarding_helper'
require 'spec_helper'

RSpec.describe OffboardingRequestBuilder do
  include OffboardingHelper

  before { @agent.make_current }
  before_all do
    @user = create_dummy_customer
    @user.make_current
  end

  before do
    @account.reload
    enable_offboarding_feature_and_flags
    @account.reload
    create_v2_fields_and_actors
  end

  after do
    disable_offboarding_feature_and_flags
  end

  def form_default_fields_v2_with_dynamic_sections(all_fields = false)
    {
      initiator: [
        { label: 'Employee Name', column_name: 'cf_employee_name', name: 'cf_employee_name', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text] , field_type: 'custom_text', field_class: 'actor_1', default: false, required: false },
        { label: 'Employee Email Address', column_name: 'actor_3', name: Offboarding::Constants::OFFBOARDING_USER_FIELD_NAME, type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email], field_type: 'custom_email', field_class: 'actor_1', default: true, required: true },
        { label: 'Reporting Manager', column_name: 'actor_2', name: 'actor_2', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint],
          field_type: 'custom_lookup_bigint', field_class: 'actor_1', default: true, required: true, field_options: { visible_in_portal: 'true', visible_in_public: false, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:agents], bot_question: '', link:'/lookup_choices', conditions: '[]' } },
        { label: 'sample cdtf', column_name: 'cdtf', name: 'cdtf', field_type: 'custom_date_time', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: 'actor_1', default: false, required: false },
        { label: 'Date of joining', column_name: 'doj', name: 'doj', field_type: 'custom_date_time', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date_time], field_class: 'actor_1', default: false, required: false, field_options: { date_only: true } },
        get_field({ type: :nested_field, level0_field_name: 'sample_nested_field' }),
        get_field({ type: :custom_multi_select_dropdown, label: 'sample_ms_field', choices: field_choices(3) }),
        get_field({ type: :custom_multi_select_dropdown, label: 'sample_ms_field_test1', choices: field_choices(3) })
      ] << (all_fields ? dynamic_section_with_all_fields : build_dynamic_section_data),
      reporting_manager: [
          {label: 'Select Block', column_name: 'block', name: 'cf_block', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Wing', column_name: 'wing', name: 'cf_wing', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false},
          {label: 'Select Workstation', column_name: 'cf_workstation_no', name: 'workstation_no', type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], field_type: 'custom_dropdown', field_class: 'actor_2', default: false, required: false}
        ]
    }
  end

  context 'Should test the build_offboarding_request method' do
    let(:subject) { Object.new.extend(OffboardingRequestBuilder) }
    let(:ofb_hash) do
      HashWithIndifferentAccess.new(
        {
          'requester_email' => @user.email,
          'ofb_fields' => {
            'cf_employee_name': 'sample',
            'cf_contact_number': 1234,
            'doj': Time.zone.now.to_s
          }
        }
      )
    end

    before do
      allow(subject).to receive(:current_account).and_return(@account)
      subject.instance_variable_set(:@requester, @user)
      subject.instance_variable_set(:@ofb_form, @account.employee_offboarding_form)
      subject.instance_variable_set(:@ofb_params, ofb_hash)
    end

    it 'should build the offboarding request object' do
      subject.build_offboarding_request

      expect(subject.instance_variable_defined?(:@offboarding_request)).to(be(true))
      expect(subject.instance_variable_get(:@offboarding_request).save).to(be(true))
      offboarding_request = subject.instance_variable_get(:@offboarding_request)
      expect(offboarding_request.actor_data[0][:field_data].detect { |i| i['name'] == 'cf_employee_name' }['value']).to(eq('sample'))
      expect(offboarding_request.actor_data[0][:field_data].detect { |i| i['name'] == 'cf_contact_number' }['value']).to(eq(1234))
    end

    context 'offboarding form fields with dynamic section' do
      before do
        create_v2_fields_and_actors(v2_fields(form_default_fields_v2_with_dynamic_sections))
        dynamic_field = @account.employee_offboarding_form.active_fields.detect { |i| i.field_options['isSection'] == 'true' }
        section_field_ids = dynamic_field.choices.first.dependent_ids&.dig(:field)
        allow_any_instance_of(Offboarding::InitiatorFormField).to(receive(:section_for).and_return(dynamic_field.fields.index_by(&:id).values_at(*section_field_ids).compact))
        subject.instance_variable_set(
          :@ofb_params,
          HashWithIndifferentAccess.new(
            {
              'requester_email' => @user.email,
              'ofb_fields' => {
                'cf_employee_name': 'sample',
                'cf_employee_email': 'sample@test.com',
                'sample_nested_field': 'subcategory 1',
                'msf_sample_ms_field': @account.employee_offboarding_form.active_fields.detect { |i| i.label == 'sample_ms_field' }.choices.first.value }
            }
          )
        )
      end

      it 'should build offboarding request object for fields with dynamic sections' do
        subject.build_offboarding_request

        expect(subject.instance_variable_defined?(:@offboarding_request)).to(be(true))
        expect(subject.instance_variable_get(:@offboarding_request).save).to(be(true))
        offboarding_request = subject.instance_variable_get(:@offboarding_request)
        expect(offboarding_request.actor_data[0][:field_data].detect { |i| i['name'] == 'cf_employee_name' }['value']).to(eq('sample'))
        expect(offboarding_request.actor_data[0][:field_data].detect { |i| i['name'] == 'cf_employee_email' }['value']).to(eq('sample@test.com'))
      end
    end

    context 'offboarding form with attachment field' do
      let(:ofb_hash) do
        HashWithIndifferentAccess.new(
          {
            'requester_email' => @user.email,
            'ofb_fields' => { 'employee_name': 'sample', 'actor_3': 'sample@test.com' }
          }
        )
      end

      before do
        subject.instance_variable_set(:@ofb_params, ofb_hash)
        create_v2_fields_and_actors_with_attachment
      end

      it 'should build offboarding request object with attachment field' do
        load_employee_offboarding_form.reload
        subject.build_offboarding_request

        expect(subject.instance_variable_defined?(:@offboarding_request)).to(be(true))
        expect(subject.instance_variable_get(:@offboarding_request).save).to(be(true))
        offboarding_request = subject.instance_variable_get(:@offboarding_request)
        expect(offboarding_request.actor_data[0][:field_data].detect { |i| i['name'] == 'employee_name' }['value']).to(eq('sample'))
        expect(offboarding_request.actor_data[0][:field_data].detect { |i| i['name'] == 'actor_3' }['value']).to(eq('sample@test.com'))
      end
    end
  end
end
