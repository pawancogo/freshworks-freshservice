# frozen_string_literal: true

require 'spec_helper'
require 'sidekiq/testing'

RSpec.describe SupportOnboardingControllerMethods do
  include Support::EmployeeOnboardingHelper
  include EmployeeOnboardingHelper
  include Catalog::ItemHelper

  # rubocop:disable Style/StringLiterals
  before do
    @account = @account.make_current
  end

  before_all do
    ActsAsTenant.current_tenant = @account
    @test_object = Object.new.extend(SupportOnboardingControllerMethods)
    @test_object.instance_variable_set(:@multiselect_fields, {})
    if @account.employee_onboarding_form.nil? # Can be removed post GA
      build_onboarding_form_v2
    else
      delete_all_actors_with_forms
      create_v2_fields_and_actors_with_bo_lookup
    end
  end

  it 'lookup Field with hash condition' do
    form = @account.employee_onboarding_form.actor_form
    form_data = construct_form_data(form.fields)
    @user = @account.users.last
    allow_any_instance_of(OnboardingData).to receive(:bo_values).and_return({id: '1', value: 'test_string'})
    create_onboarding_request(form_data.to_json)
    allow(@test_object).to receive(:bo_values).and_return({id: '1', value: 'test_string'})
    @test_object.instance_variable_set(:@hr_data, @onboarding_request.initiator_data)
    response = @test_object.safe_send(:construct_field_data)
    expect(response[5][:value]).to eq('1')
  end

  it '#construct_lookup_field_data should handle CO lookup field' do
    field_data = { id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 501, label: 'dummy', value: '1', datasource: 'bo_48' }
    allow(@test_object).to receive(:bo_value).and_return('dummy_co_value')
    item_data = {}
    item_data[1] = {}
    transient_item_values = {}
    @test_object.instance_variable_set(:@item_data, item_data)
    @test_object.instance_variable_set(:@transient_item_values, transient_item_values)
    @test_object.safe_send(:construct_lookup_field_data, field_data, 1)
    expect(item_data.dig(1, 'cf_dummy_1', :name)).to eq('dummy_co_value')
    expect(transient_item_values.dig('cf_dummy_1')).to eq('1')

    @test_object.remove_instance_variable(:@item_data)
    @test_object.remove_instance_variable(:@transient_item_values)
  end

  it '#construct_lookup_field_data should handle CO lookup multiselect field' do
    field_data = { id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 502, label: 'dummy', value: ['1'], datasource: 'bo_48' }
    allow(@test_object).to receive(:bo_source_values).and_return([[1, 'dummy_co_value']])
    item_data = {}
    item_data[1] = {}
    transient_item_values = {}
    @test_object.instance_variable_set(:@item_data, item_data)
    @test_object.instance_variable_set(:@transient_item_values, transient_item_values)

    @test_object.safe_send(:construct_lookup_field_data, field_data, 1)

    expect(item_data.dig(1, 'cf_dummy_1').class).to eq(Array)
    expect(item_data.dig(1, 'cf_dummy_1').first[:name]).to eq('dummy_co_value')
    expect(transient_item_values.dig('cf_dummy_1')).to eq('1')

    @test_object.remove_instance_variable(:@item_data)
    @test_object.remove_instance_variable(:@transient_item_values)
  end

  it '#sanitize_field should sanitize html content with ampersand' do
    field_data = [{ id: '453bf7e6-1dc5-43de-b847-c4401f93d91a', name: 'cf_dummy_1', text: 'dummy', type: 1001, label: 'dummy', value: '<script>test</script> & test' }]
    response = @test_object.safe_send(:sanitize_field_data, field_data.map(&:stringify_keys))
    expect(response.first["value"]).to eq(" & test")
  end

  describe '#load_user_requests' do

    before do
      create_onboarding_template({:name => "Parent Template"}, true)
      @user = create_dummy_customer
    end

    it 'loads in-progress onboarding requests' do
      allow_any_instance_of(described_class).to receive(:session).and_return(eob_created_by: nil)
      allow_any_instance_of(described_class).to receive(:params).and_return(eob_created_by: @account.users.last)
      @current_filter = :in_progress
      load_user_requests
    end

    it 'loads closed onboarding requests' do
      allow_any_instance_of(described_class).to receive(:session).and_return(eob_created_by: nil)
      allow_any_instance_of(described_class).to receive(:params).and_return(eob_created_by: @account.users.last, category: "closed")
      allow_any_instance_of(described_class).to receive(:set_cookie).and_return(:closed)
      @current_filter = :closed
      load_user_requests
      @test_object.safe_send(:get_status)
    end
 end
 # rubocop:enable Style/StringLiterals
end
