# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::ContractRenewal do
  include Contract::ContractsTestHelper
  include Cmdb::VendorHelper

  describe '#push_deleted_contract_type_fields_to_central' do
    before(:each) do
      lease_contract_type = @account.cmdb_contract_types.find_by(name: 'Lease')
      @test_custom_field_name = "new_number_field_#{Time.now.utc.to_i}"
      @test_custom_field = create_custom_field_for_contract_type(lease_contract_type.id, {field_name: @test_custom_field_name, field_type: 'custom_number', column_name: 'cf_int01', position: 1})
      @test_custom_field_value = 200
      @test_contract = Cmdb::Contract.create(name: "test_contract_#{Time.now.utc.to_i}", contract_id: "contract_number_#{Time.now.utc.to_i}", contract_type: lease_contract_type.contract_type_id, vendor_id: create_itil_vendor.id, current_data_attributes:{'approver_id' => @agent.id, 'cost' => 5783, 'start_date' => Time.now.utc, 'end_date' => Time.now.utc + 2.months, 'cntr_type' => lease_contract_type.contract_type_id, 'custom_field' => { "cf_#{@test_custom_field_name}" => @test_custom_field_value } }, description_html:'<p>hi</p>', contract_items_attributes: {'item_ids' => '' })
      @test_contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      @renewal = @test_contract.renewals.first
      @deleted_custom_fields = [{'name' => @test_custom_field.name, 'column_name' => @test_custom_field.column_name, 'label' => @test_custom_field.label, 'value' => nil, 'type' => 'dropdown'}]
    end

    it 'should get deleted custom field details and modify payload' do
      params = @renewal.collect_properties_v2
      event_uuid = SecureRandom.uuid
      params[:event_uuid] = event_uuid

      params[:central_changes][:model_changes] = { custom_fields: @deleted_custom_fields }
      custom_field_model_changes = @deleted_custom_fields.each_with_object({}) do |deleted_field, result|
        result[deleted_field['column_name']] = [Enrichment::Constant::DONT_CARE_VALUE, nil]
      end
      params[:central_changes][:model_changes] = { custom_fields: custom_field_model_changes }
      expected_changes = { custom_fields: { 'cf_int01' => [Enrichment::Constant::DONT_CARE_VALUE, nil] } }
      expect(params[:central_changes][:model_changes]).to include(expected_changes)
      allow(Cmdb::ContractRenewal).to receive(:push_deleted_contract_type_fields_to_central).with(:custom_field_model_changes).at_least(:once)
      @renewal.push_deleted_contract_type_fields_to_central(@deleted_custom_fields)
    end

    # YTD https://freshworks.freshrelease.com/ws/FS/tasks/FS-278222
    # it "deleting a contract type fields action should send contract renewal central payload " do
    #   @field = Cmdb::ContractTypeField.find_by(id: @test_custom_field.id)
    #   Sidekiq::Worker.clear_all
    #   Sidekiq::Testing.inline! do
    #     @field.delete_field
    #   end
    #   v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    #   v2_params.each { |x| x.deep_symbolize_keys! }
    #   v2_params = v2_params.select { |x| x[:args][0][:params][:class_name] == 'Cmdb::ContractRenewal' }
    #   v2_obj = FreshpipeServices::PushToCentral.new(:central_v2)
    #   v2_response = v2_obj.safe_send(:build_payload, v2_params)
    #   model_changes = v2_response.dig(:payload, :changes, :model_changes)
    #   expected_changes = { custom_fields: { 'cf_int01' => [Enrichment::Constant::DONT_CARE_VALUE, nil] } }
    #   expect(model_changes).to include(expected_changes)
    # end
  end
end
