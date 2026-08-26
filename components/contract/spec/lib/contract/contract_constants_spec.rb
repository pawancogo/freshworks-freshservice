# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Contract::ContractConstants, type: :unit do
  include Contract::ContractsTestHelper

  before do
    @account.make_current
  end

  describe '.not_null_field' do
    context 'when itam is powered from device42' do
      before do
        @account.enable_itam_powered_from_device42!
        @account.reload.make_current
      end

      it 'should return NOT_NULL_FIELD_D42' do
        expect(Contract::ContractConstants.not_null_field).to eq(Contract::ContractConstants::NOT_NULL_FIELD_D42)
      end

      it 'should include d42_vendor_id in the fields' do
        expect(Contract::ContractConstants.not_null_field).to include(:d42_vendor_id)
      end
    end

    context 'when itam is not powered from device42' do
      before do
        @account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?
        @account.reload.make_current
      end

      it 'should return NOT_NULL_FIELD' do
        expect(Contract::ContractConstants.not_null_field).to eq(Contract::ContractConstants::NOT_NULL_FIELD)
      end

      it 'should not include d42_vendor_id in the fields' do
        expect(Contract::ContractConstants.not_null_field).not_to include(:d42_vendor_id)
      end
    end
  end

  describe '.default_filter_fields' do
    context 'when itam is powered from device42' do
      before do
        @account.enable_itam_powered_from_device42!
        @account.reload.make_current
      end

      it 'should include not_null_field and additional fields' do
        expected_fields = Contract::ContractConstants::NOT_NULL_FIELD_D42 + [:group_id, :"cmdb_contract_renewals.end_date"]
        expect(Contract::ContractConstants.default_filter_fields).to eq(expected_fields)
      end

      it 'should include d42_vendor_id' do
        expect(Contract::ContractConstants.default_filter_fields).to include(:d42_vendor_id)
      end
    end

    context 'when itam is not powered from device42' do
      before do
        @account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?
        @account.reload.make_current
      end

      it 'should include not_null_field and additional fields' do
        expected_fields = Contract::ContractConstants::NOT_NULL_FIELD + [:group_id, :"cmdb_contract_renewals.end_date"]
        expect(Contract::ContractConstants.default_filter_fields).to eq(expected_fields)
      end

      it 'should not include d42_vendor_id' do
        expect(Contract::ContractConstants.default_filter_fields).not_to include(:d42_vendor_id)
      end
    end
  end
end
