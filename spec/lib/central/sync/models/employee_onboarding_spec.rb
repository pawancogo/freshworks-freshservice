# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Central::Sync::Models::EmployeeOnboarding do
  include Support::EmployeeOnboardingHelper
  include EmployeeOnboardingHelper
  include ResyncHelper
  include TicketHelper
  include LookupFieldsHelper
  include JsonPattern
  include Itil::RequesterGroupHelper
  include Catalog::ItemHelper
  include GroupHelper

  setup :activate_authlogic

  before_all do
    @account.employee_onboarding_form.destroy
    @account.reload
    @requester_group = add_requester_group(@account)
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                            active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: 'Contract Manager').id , scope: 0, group_id: nil}], group_id: @agent_group.id})
    @initiator_id = FormService::EmpOnboardingConstants::INITIATOR
    @initiator_form_name = "actor_#{@initiator_id}"

    @user = @agent.user

    build_form

    delete_all_actors_with_forms
    create_v2_fields_and_actors
    create_onboarding_lookup_field

    @account.employee_onboarding_form.update_active(true)
  end

  before(:each) do
    log_in(@user)
    @account.clear_onboarding_groups_from_cache
  end


  describe '#sync' do

    before do
      allow(controller).to receive(:current_user).and_return(current_user)
      form = @account.employee_onboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      @test_onb_req = create_onboarding_request(form_data.to_json)
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'onboarding_request_sync' }
      let(:entity) { @test_onb_req }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '987vin-3434'
      @account.make_current
      Account.current.reload
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_onboarding'}).persist
      expect_any_instance_of(OnboardingRequest).to receive(:collect_properties_v2).with({payload_type: 'onboarding_request_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      params = {job_id: job_id, model: 'employee_onboarding', meta: 'testing_meta', id: [@test_onb_req.id], pipeline: 'central', account_id: @account.id }
      described_class.new(params).sync
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      update_time(@test_onb_req)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_onboarding'}).persist
      expect_any_instance_of(OnboardingRequest).to receive(:collect_properties_v2).with({payload_type: 'onboarding_request_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      params = {job_id: job_id, model: 'employee_onboarding', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@test_onb_req)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_onboarding'}).persist
      expect_any_instance_of(OnboardingRequest).to receive(:collect_properties_v2).with({payload_type: 'onboarding_request_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      params = {job_id: job_id, model: 'employee_onboarding', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_onboarding'}).persist
      params = {job_id: job_id, model: 'employee_onboarding', meta: 'testing_meta', id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end