# frozen_string_literal: true
require_relative '../../../../spec_helper'
require_relative '../../../../offboarding_helper'
require_relative '../../../../../../../spec/support/resync_helper'

RSpec.describe Central::Sync::Models::EmployeeOffboarding do
  include OffboardingHelper
  include ResyncHelper
  include LookupFieldsHelper
  include TicketHelper
  include JsonPattern
  include Itil::RequesterGroupHelper
  include Catalog::ItemHelper
  include GroupHelper

  setup :activate_authlogic

  before_all do
    enable_offboarding_feature_and_flags
    @requester_group = add_requester_group(@account)
    @agent_group = create_group(@account, {name:  Faker::Name.name})
    @agent = add_agent_to_account(@account, { first_name: 'testing', last_name: 'lname', email: Faker::Internet.email,
                                            active: 1, user_roles_attributes: [{role_id: @account.roles.find_by(name: 'Contract Manager').id , scope: 0, group_id: nil}], group_id: @agent_group.id})
    @initiator_id = Offboarding::Constants::INITIATOR
    @initiator_form_name = "actor_#{@initiator_id}"

    @user = @agent.user

    build_form
    build_asset_form
    build_software_form

    delete_all_actors_with_forms
    create_v2_fields_and_actors
    create_offboarding_lookup_field

    @account.employee_offboarding_form.update_active(true)
  end

  before(:each) do
    log_in(@user)
    @account.clear_offboarding_groups_from_cache
  end

  describe '#sync' do

    before do
      allow(controller).to receive(:current_user).and_return(@user)
      form = @account.employee_offboarding_form.actor_form(@initiator_id)
      form_data = construct_form_data(form.fields)
      @test_offb_req = create_offboarding_request(form_data.to_json)
    end

    it_should_behave_like :Resync_models do
      let(:payload_type) { 'offboarding_request_sync' }
      let(:entity) { @test_offb_req }
    end

    it 'should push data to central and sync status should be completed using id' do
      job_id = '984vin-3434'
      @account.make_current
      Account.current.reload
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_offboarding'}).persist
      expect_any_instance_of(Offboarding::OffboardingRequest).to receive(:collect_properties_v2).with({payload_type: 'offboarding_request_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      params = {job_id: job_id, model: 'employee_offboarding', meta: 'testing_meta', id: [@test_offb_req.id], pipeline: 'central', account_id: @account.id }
      described_class.new(params).sync
    end

    it 'should push data to central and sync status should be completed using created_at time' do
      job_id = '983d-347s'
      update_time(@test_offb_req)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_offboarding'}).persist
      expect_any_instance_of(Offboarding::OffboardingRequest).to receive(:collect_properties_v2).with({payload_type: 'offboarding_request_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      params = {job_id: job_id, model: 'employee_offboarding', meta: 'testing_meta', created_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
    end

    it 'should push data to central and sync status should be completed using updated_at time' do
      job_id = '9843d-347r'
      update_time(@test_offb_req)
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_offboarding'}).persist
      expect_any_instance_of(Offboarding::OffboardingRequest).to receive(:collect_properties_v2).with({payload_type: 'offboarding_request_sync', meta: 'testing_meta', re_sync: true}).at_least(:once)
      params = {job_id: job_id, model: 'employee_offboarding', meta: 'testing_meta', updated_at: {start: (Time.zone.now + 10.days).strftime('%d-%m-%Y'), end: (Time.zone.now + 12.days).strftime('%d-%m-%Y')}.with_indifferent_access, pipeline: 'central'}
      described_class.new(params).sync
    end

    it 'should change sync status to error if sync failed' do
      job_id = '9849n-347g'
      Central::SyncStatus.new({job_id: job_id, account_id: @account.id, entity: 'employee_offboarding'}).persist
      params = {job_id: job_id, model: 'employee_offboarding', meta: 'testing_meta', id: [123], pipeline: 'central'}
      allow_any_instance_of(described_class).to receive(:process_records).and_raise(StandardError)
      described_class.new(params).sync
      sync_status = Central::SyncStatus.fetch(job_id)
      expect(sync_status&.status).to eq('ERROR')
    end
  end
end
