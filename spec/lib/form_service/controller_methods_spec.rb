# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe FormService::ControllerMethods do
  include Support::EmployeeOnboardingHelper
  include EmployeeOnboardingHelper
  include Catalog::ItemHelper

  before_all do
    ActsAsTenant.current_tenant = @account
    @test_object = Object.new.extend(FormService::ControllerMethods)
    if @account.employee_onboarding_form.nil? # Can be removed post GA
      build_onboarding_form_v2
    else
      delete_all_actors_with_forms
      create_v2_fields_and_actors
    end
  end

  it 'lookup Field with hash condition' do
    actor_form = load_actor_form(id: 1)
    department_condition = @account.departments.last.id
    actor_form.fields.last.field_options['conditions'] = "{\"agent\":[{\"name\":\"department_id\",\"operator\":\"is\",\"value\":\"#{department_condition}\"}],\"requester\":[{\"name\":\"department_id\",\"operator\":\"is\",\"value\":\"#{department_condition}\"}]}"
    response = @test_object.safe_send(:deserialize_conditions, actor_form.fields.last)
    expect(response.is_a?(Hash)).to be(true)
  end

  describe '#parse_field_param' do
    let(:class_name) { ServiceFormField }
    let(:field_position) { 1 }

    context 'when field_param type is custom_static_rich_text' do
      it 'sanitizes the label field with CONTENT_FIELD_WHITELIST' do
        field_param = {
          'type' => ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text],
          'label' => '<p>Valid Content</p><script>alert("test")</script>',
          'field_options' => { content_name: '<b>Content Name</b>' }
        }.deep_dup
        @test_object.parse_field_param(field_param, field_position, class_name)

        expect(field_param[:label]).to eq('&lt;p&gt;Valid Content&lt;/p&gt;')
        expect(field_param[:field_options][:content_name]).to eq('Content Name')
      end
    end

    context 'when field_param label contains a valid link' do
      it 'sanitizes the label field while preserving safe attributes' do
        field_param = {
          'type' => ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text],
          'label' => '<a href="http://google.com">click here</a>',
          'field_options' => { content_name: '<b>Content Name</b>' }
        }.deep_dup
        @test_object.parse_field_param(field_param, field_position, class_name)

        expect(field_param[:label]).to eq('&lt;a href=&quot;http://google.com&quot; rel=&quot;noreferrer noopener&quot;&gt;click here&lt;/a&gt;')
        expect(field_param[:field_options][:content_name]).to eq('Content Name')
      end
    end

    context 'when field_param label contains an unsafe link' do
      it 'sanitizes the label field by removing unsafe attributes' do
        field_param = {
          'type' => ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text],
          'label' => '<a href="javascript:alert(document.cookie)">click here</a>',
          'field_options' => { content_name: '<b>Content Name</b>' }
        }.deep_dup
        @test_object.parse_field_param(field_param, field_position, class_name)

        expect(field_param[:label]).to eq('&lt;a rel=&quot;noreferrer noopener&quot;&gt;click here&lt;/a&gt;')
        expect(field_param[:field_options][:content_name]).to eq('Content Name')
      end
    end
  end
end
