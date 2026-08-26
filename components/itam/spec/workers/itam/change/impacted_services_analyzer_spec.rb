# frozen_string_literal: true
require 'rails_helper'
require 'faker'
require_relative '../../../../../asset/spec/helpers/asset/assets_test_helper'
require_relative '../../../../../change/spec/helpers/change/changes_test_helper'
require_relative '../../../helpers/impacted_services_analyzer_test_helper'

RSpec.describe Itam::Change::ImpactedServicesAnalyzer, type: :worker do
  include Itil::ChangeHelper
  include Change::ChangesTestHelper
  include Itam::ImpactedServicesAnalyzerTestHelper

  let(:impacted_services_mock_response) { build_impacts_response([11, 12, 13, 14]) }
  let(:refreshed_impacts) { build_impacts_response([11, 12, 13, 14, 15]) }
  let(:empty_impacts) { build_impacts_response([], true) }
  let(:error_response) { build_error_response() }
  let(:impacts_response_two) { build_impacts_response([13, 14]) }
  let(:limit_exceeded_impacts_response) { build_impacts_response((1..300).to_a) }
  let(:service_impacts199) { build_impacts_response((1..199).to_a) }
  let(:two_impacts) { build_impacts_response([11, 12]) }
  let(:one_impact) { build_impacts_response([12]) }
  let(:updated_impacts) { build_impacts_response([11]) }
  let(:worker) { described_class.new }
  let(:change_window) { create_change_window({ workspace_id: Workspace.current.display_id }) }
  let(:change) { create_change({ change_window_id: change_window.id }) }

  before do
    @agent.make_current
    @account.enable_itam_powered_from_device42!
  end

  after(:all) do
    @account.clear_itam_powered_from_device42!
  end

  describe 'impact analysis' do

    before(:each) do
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: impacted_services_mock_response))
      @ci_id = Faker::Number.number(digits: 2)
      change.cmdb_requests.new(item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save! # Create a change to CI association
    end

    it 'should associate all business service impacts for the ci associated to the change' do
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      expected_impact_ids = impacted_services_mock_response['associations'].map { |x| x['id'].to_i }.sort
      expected_service_associations = (impacted_services_mock_response['associations'].size)
      all_actual_associations = change.cmdb_requests
      actual_item_types = change.services
      actual_added_by_ids = change.impacted_itam_services.pluck(:item_id)
      expect(all_actual_associations.count).to eql(expected_service_associations + 1) # User added CI along with service impacts
      expect(actual_added_by_ids).to eql(expected_impact_ids)
      expect(actual_item_types.size).to eql(expected_service_associations)
      expect(actual_added_by_ids.size).to eql(expected_service_associations)
    end

    it 'should disassociate all business service impacts for the ci disassociated from the change' do
      # Step 1: Associate the asset
      args_add = { id: change.id, refresh: false, assets_added: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args_add)
      associations = change.impacted_itam_services
      expected_associations_count = impacted_services_mock_response['associations'].size
      expect(expected_associations_count).to eql(associations.count) # Ensure impacts exists
      # Step 2: Disassociate the asset
      change.cmdb_requests.where('item_id = ?', @ci_id).first.destroy!
      args_remove = { id: change.id, refresh: false, assets_removed: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args_remove)
      actual_associations = change.cmdb_requests
      expect(actual_associations.count).to be(0)
    end
  end

  describe 'impact analyzer for change with multiple user associations' do

    before do
      @asset_one_id, @asset_two_id = (10..99).to_a.sample(2) # distinct item_ids (Faker pairs can collide)
      @reader_double = instance_double('ImpactedServicesReader')
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(@reader_double)
      change.cmdb_requests.new(item_id: @asset_one_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
      change.cmdb_requests.new(item_id: @asset_two_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
    end

    it 'should remove impacts only for the dissociated CI' do
      allow(@reader_double).to receive(:list).with(hash_including(related_resource_id: @asset_one_id, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(two_impacts)
      allow(@reader_double).to receive(:list).with(hash_including(related_resource_id: @asset_two_id, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(impacts_response_two)
      allow_any_instance_of(Itam::Services::Cmdb::ConfigItemsReader).to receive(:list).and_return(build_business_service_response([11, 12, 13, 14]))
      # Add 2 user requests; 1 user req - 2 impacts; 2 user req - 4 impacts; Remove 1 user req; Should: Remain with 2 impacts and 1 user request
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @asset_one_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }, { item_id: @asset_two_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      change.cmdb_requests.where('item_id = ?', @asset_one_id).first.destroy! # Remove one user request
      args = { id: change.id, refresh: false, assets_removed: [{ item_id: @asset_one_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      expect(RequestStore.store[:item_data]).to eq({"business_services" => {11 => {"name" => "asset_11"}, 12 => {"name" => "asset_12"}}})  
      actual_impacts = change.impacted_itam_services.pluck(:item_id)
      expect(actual_impacts).to eq([13, 14])
      expect(actual_impacts.count).to be(2)
    end

    it 'should remove all impacts for the dissociated CI and retain the common impacts' do
      allow(@reader_double).to receive(:list).with(hash_including(related_resource_id: @asset_one_id, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(two_impacts) # 2 impacts: 11, 12
      allow(@reader_double).to receive(:list).with(hash_including(related_resource_id: @asset_two_id, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(impacted_services_mock_response) # 4 impacts: 11, 12, 13, 14
      allow_any_instance_of(Itam::Services::Cmdb::ConfigItemsReader).to receive(:list).and_return(build_business_service_response([11, 12, 13, 14]))
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @asset_one_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }, { item_id: @asset_two_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      change.cmdb_requests.where('item_id = ?', @asset_two_id).first.destroy! # Remove one user request
      args = { id: change.id, refresh: false, assets_removed: [{ item_id: @asset_two_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      actual_user_association = change.cmdb_requests.where('added_by = ?', Itam::Cmdb::Request::ADDED_BY[:user])
      actual_impacts = change.impacted_itam_services.pluck(:item_id)
      expect(actual_user_association.count).to eq(1)
      expect(actual_impacts).to eq(two_impacts['associations'].map { |x| x['id'].to_i }.sort)
    end

    it 'should clear stale impacts when impacts are removed for a CI in device42 but are present in impacted ITAM services' do
      allow_any_instance_of(Itil::Change).to receive(:config_item_details).and_return(Itam::Cmdb::AssociatedInventoryAndServicesCentralFieldsService::CI_CENTRAL_FIELDS.index_with { [] })
      allow(@reader_double).to receive(:list).and_return(two_impacts) # 11, 12 for both CIs
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @asset_one_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets] }, { item_id: @asset_two_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets] }] }
      worker.perform(args)
      # assertions
      expect(change.impacted_itam_services.count).to be(2)
      # Now impacts for asset one and two is updated to a single impact 11, now 12 should be cleared
      allow(@reader_double).to receive(:list).and_return(updated_impacts) # single impact: 11
      allow_any_instance_of(Itam::Services::Cmdb::ConfigItemsReader).to receive(:list).and_return(build_business_service_response([11]))
      itam_user_request = Account.current.cmdb_requests.where('added_by = ? AND item_id=?', Itam::Cmdb::Request::ADDED_BY[:user], @asset_two_id).first
      itam_user_request.reanalyse_impacts = true
      Sidekiq::Testing.inline! { itam_user_request.destroy! }
      service_impacts = change.impacted_itam_services
      expect(service_impacts.size).to be(1)
      expect(service_impacts.first.item_id).to be(11)
    end
  end

  describe 'refresh impacts' do
    before(:each) do
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader1', list: impacted_services_mock_response), double('Reader2', list: refreshed_impacts))
      # Avoid 10–99: collision with impact ids 11–15 drops the analyser row via RequestsBuilder#remove_duplicates.
      @ci_id = generate_ci_ids(1).first
      change.cmdb_requests.new(item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
    end
    it 'should evaluate all business service impacts and add new impacts (if found) for all the associated cis ' do
      # Step 1: Call to add impacts
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services] }] }
      worker.perform(args) # Init impacts call
      # Assertion on old impacts count
      actual_association_count = change.impacted_itam_services.count # Actual records
      expected_association_count = impacted_services_mock_response['associations'].count # impacts: 4
      expect(actual_association_count).to eql(expected_association_count)
      # Step 2: Add/detect new impact in refresh call
      args = { id: change.id, refresh: true, assets_added: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services] }] }
      worker.perform(args) # refresh call
      # Assertion on new impacts after refresh
      expected_impact_ids = refreshed_impacts['associations'].map { |x| x['id'].to_i }.sort
      expected_impacts_count = refreshed_impacts['associations'].size
      associations = change.cmdb_requests # Actual records
      actual_user_association_count = associations.filter_map { |e| e.item_id if e.added_by.eql?(Itam::Cmdb::Request::ADDED_BY[:user]) }.size
      actual_impact_ids = associations.impacted_itam_services.pluck(:item_id).sort
      expect(actual_user_association_count).to be(1)
      expect(actual_impact_ids).to eql(expected_impact_ids)
      expect(actual_impact_ids.size).to eql(expected_impacts_count)
    end
  end

  describe 'impact analyser with updated impacts' do
    before(:each) do
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader1', list: two_impacts), double('Reader2', list: one_impact))
      # Avoid item_id collision with two_impacts [11, 12]: user BS row shares (item_id, item_type) with
      # existing device42_cmdb_requests, so RequestsBuilder#remove_duplicates drops the analyser row.
      @ci_id = generate_ci_ids(1).first
      change.cmdb_requests.new(item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
    end

    it 'should remove all stale impacts if CI is disassociated from the change ' do
      # Step 1: Call to add impacts
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services] }] }
      worker.perform(args) # Init impacts call
      # Assertion on old impacts count
      actual_association_count = change.impacted_itam_services.count # Actual records
      expected_association_count = two_impacts['associations'].count
      expect(actual_association_count).to eql(expected_association_count)
      allow_any_instance_of(Itam::Services::Cmdb::ConfigItemsReader).to receive(:list).and_return(build_business_service_response([11]))
      change.cmdb_requests.where('item_id = ?', @ci_id).first.destroy!
      args = { id: change.id, refresh: false, assets_removed: [{ item_id: @ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services] }] }
      worker.perform(args) # Init impacts call
      expect(change.cmdb_requests.size).to be(0)
    end
  end

  describe 'impact analyzer for stale impacts' do
    before(:each) do
      @asset_ci_id = Faker::Number.number(digits: 2)
      business_service_one_id = two_impacts['associations'][0]['id']
      reader_double = double('ImpactedServicesReader')
      # allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader1', list: two_impacts))
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(reader_double)
      allow(reader_double).to receive(:list).and_return(two_impacts, {})
      # Associated asset to change
      change.cmdb_requests.new(item_id: @asset_ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
      # Added business service to change by user
      change.cmdb_requests.new(item_id: business_service_one_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save!
    end

    it 'should clear business service added by impacted service analyser and not user added business service from the associated asset' do
      # Step 1: Call to add impacts
      args = { id: change.id, refresh: false, assets_added: [{ item_id: @asset_ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets] }] }
      worker.perform(args) # Init impacts call
      # Assertion on old impacts count
      actual_impacts_count = change.impacted_itam_services.count # Actual records
      actual_service_association_count = change.services.size
      expect(actual_impacts_count).to be(1)
      expect(actual_service_association_count).to be(2)
      change.cmdb_requests.where('item_id = ?', @asset_ci_id).first.destroy!
      args = { id: change.id, refresh: false, assets_removed: [{ item_id: @asset_ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets] }] }
      worker.perform(args) # Init impacts call
      expect(change.cmdb_requests.size).to be(1)
    end
  end

  describe 'worker failures' do
    it 'should handle exceptions with proper error logs' do
      allow(Rails.logger).to receive(:tagged).and_call_original
      allow(Rails.logger).to receive(:error)
      allow(worker).to receive(:process).and_raise('Simulated error')
      worker.perform({ id: 1, refresh: false, assets_added:[{ item_id: 2, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] })
      expect(Rails.logger).to have_received(:tagged).with("ImpactedServiceAnalyser-#{Account.current.try(:id)}")
      expect(Rails.logger).to have_received(:error).with(/Simulated error/)
    end

    it 'should handle erroneous impacts response from device42 gracefully with an exception message' do
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: error_response))
      allow(Rails.logger).to receive(:error)
      ci_id = Faker::Number.number(digits: 2)
      change.cmdb_requests.new(item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save! # Create a change to CI association
      args = { id: change.id, refresh: false, assets_added: [{ item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      associations = change.impacted_itam_services
      expect(associations).to be_empty
      expect(Rails.logger).to have_received(:error).with(/error occurred in D42 CI impacts response/)
    end

    it 'should handle empty list of impacts received from device42 when assets are added' do
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: empty_impacts))
      allow(Rails.logger).to receive(:error)
      ci_id = Faker::Number.number(digits: 2)
      args = { id: change.id, refresh: false, assets_added: [{ item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      expect(change.services).to be_empty
    end

    it 'should handle empty list of impacts received from device42 when assets are removed' do
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: empty_impacts))
      allow(Rails.logger).to receive(:error)
      ci_id = Faker::Number.number(digits: 2)
      args = { id: change.id, refresh: false, assets_removed: [{ item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      worker.perform(args)
      expect(change.services).to be_empty
    end

    it 'should throw error if system user is not set, as device42 API invocations will require user context' do
      # Stub ProxyService to raise on perform
      proxy_service_double = double('ProxyService')
      allow(proxy_service_double).to receive(:perform).and_raise(StandardError, 'Something went wrong')
      allow(Itam::AuthGateway::Device42Core::ProxyService).to receive(:new).and_return(proxy_service_double)
      # Stub Account to simulate missing system user
      allow(Account.current).to receive(:system_user_from_cache).and_return(nil)
      # Stub logger to silence/log check
      allow(Rails.logger).to receive(:error)
      # Create test data
      ci_id = Faker::Number.number(digits: 2)
      change.cmdb_requests.create!(item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources], added_by: Itam::Cmdb::Request::ADDED_BY[:user])
      args = { id: change.id, refresh: false, assets_added: [{ item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:resources] }] }
      # Perform worker
      worker = described_class.new
      worker.perform(args)
      # Expectations
      expect(Rails.logger).to have_received(:error).with(/D42 API Error:.*Account:/)
      expect(change.reload.impacted_itam_services.count).to eq(0)
    end

  end

  describe 'cmdb request associations' do
    after(:each) do
      @account.clear_itam_powered_from_device42!
    end

    it 'should return cmdb_requests when itam_powered_from_device42 is enabled' do
      @account.enable_itam_powered_from_device42!
      records = Account.current.cmdb_requests.impacted_itam_services
      records.each do |record|
        expect(record).to be_a(Itam::Cmdb::Request)
      end
    end

    it 'should return cmdb_requests when itam_powered_from_device42 is enabled' do
      records = Account.current.cmdb_requests.impacted_itam_services
      records.each do |record|
        expect(record).to be_a(Cmdb::Request)
      end
    end
  end

  describe 'device42 cmdb request' do

    before(:each) do
      ci_id = Faker::Number.number(digits: 2)
      @account.cmdb_requests.new(item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:user], requestable_type: 'Itil::Change', requestable_id: change.id).save! # Create a change to CI association
    end

    it 'should trigger impact analysis for change when association is removed' do
      allow_any_instance_of(Itam::Cmdb::Request).to receive(:analyse_impacts?).and_return(true)
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(double('Reader', list: empty_impacts))
      Sidekiq::Testing.inline! { @account.cmdb_requests.first.destroy! }
      expect(@account.cmdb_requests.size).to be(0)
    end
  end

  describe 'service impacts limit handler' do
    before(:each) do
      @reader_double = instance_double('ImpactedServicesReader')
      allow(Itam::Services::Cmdb::ImpactedServicesReader).to receive(:new).and_return(@reader_double)
    end

    it 'should trim the change impacts if it exceeds the limit of 200 impacts' do
      ci_id = Faker::Number.number(digits: 2)
      allow(@reader_double).to receive(:list).with(hash_including(related_asset_id: ci_id, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(limit_exceeded_impacts_response)
      change.cmdb_requests.new(item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save! # Create a change to CI association
      args = { id: change.id, refresh: false, assets_added: [{ item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets] }] }
      worker.perform(args)
      expect(change.impacted_itam_services.count).to be(Itam::Constants::MAX_IMPACTED_SERVICES_PER_CHANGE)
    end

    it 'should retain existing impacts and store new impacts which fit in remaining limit upto 200' do
      ci_id = Faker::Number.number(digits: 2)
      allow(@reader_double).to receive(:list).with(hash_including(related_asset_id: ci_id, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(limit_exceeded_impacts_response) # 1..300
      change.cmdb_requests.new(item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save! # Create a change to CI association
      (1..195).to_a.each { |val| @account.cmdb_requests.new(item_id: val, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser], requestable_type: 'Itil::Change', requestable_id: change.id).save! }
      args = { id: change.id, refresh: false, assets_added: [{ item_id: ci_id, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets] }] }
      worker.perform(args)
      newly_added_impacts = change.cmdb_requests.last(5).pluck(:item_id)
      expected_new_impacts = [196, 197, 198, 199, 200]
      expect(change.impacted_itam_services.count).to be(Itam::Constants::MAX_IMPACTED_SERVICES_PER_CHANGE)
      expect(newly_added_impacts).to eql(expected_new_impacts)
    end

    it 'should allow new service impacts once stale impacts are removed' do
      ci_id_one, ci_id_two = (10..99).to_a.sample(2)
      change.cmdb_requests.new(item_id: ci_id_one, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save! # Create a change to CI association
      change.cmdb_requests.new(item_id: ci_id_two, item_type: Itam::Cmdb::Request::ITEM_TYPE[:assets], added_by: Itam::Cmdb::Request::ADDED_BY[:user]).save! # Create a change to CI association
      (1..200).to_a.each { |val| @account.cmdb_requests.new(item_id: val, item_type: Itam::Cmdb::Request::ITEM_TYPE[:business_services], added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser], requestable_type: 'Itil::Change', requestable_id: change.id).save! }
      allow(@reader_double).to receive(:list).with(hash_including(related_asset_id: ci_id_one, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(service_impacts199)
      allow(@reader_double).to receive(:list).with(hash_including(related_asset_id: ci_id_two, types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES), {}).and_return(build_impacts_response([210, 211]))
      allow_any_instance_of(Itam::Services::Cmdb::ConfigItemsReader).to receive(:list).and_return(build_business_service_response((1..200).to_a + [210, 211]))
      args = { id: change.id, refresh: true, assets_added: [] }
      worker.perform(args)
      service_impacts = change.cmdb_requests.impacted_itam_services
      expect(service_impacts.size).to be(Itam::Constants::MAX_IMPACTED_SERVICES_PER_CHANGE)
    end
  end
end
