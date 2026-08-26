# frozen_string_literal: true

require_relative '../../spec_helper'

describe Cmdb::ContractsController, type: :controller do
  include Cmdb::CmdbTestHelper
  include Cmdb::VendorHelper
  include AttachmentHelper
  include Cmdb::RedisClearHelper
  include Contract::ContractsTestHelper

  setup :activate_authlogic

  before do
    remove_total_asset_key(@account)
    @account.reload
    @account.make_current
    login_admin
    stub_attachment_virus_check
    allow_any_instance_of(User).to receive(:privilege?).and_return(true)
    allow_any_instance_of(Itil::Vendor).to receive(:validate_required_fields?).and_return(false)
    allow_any_instance_of(Itil::Vendor).to receive(:fields_initialize).and_return(true)
    allow_any_instance_of(Itil::Vendor).to receive(:fields).and_return([])
  end

  let(:vendor) { create_itil_vendor }

  describe '#index vendor preloading optimization' do
    let(:vendor_one) { double('Itam::Vendor', id: 1, vendor_id: '1', name: 'Vendor One') }
    let(:vendor_two) { double('Itam::Vendor', id: 2, vendor_id: '2', name: 'Vendor Two') }
    let(:vendor_three) { double('Itam::Vendor', id: 3, vendor_id: '3', name: 'Vendor Three') }

    context 'when itam_powered_from_device42 is enabled' do
      before do
        @account.enable_itam_powered_from_device42!
        Cmdb::Contract.destroy_all
        allow_any_instance_of(Cmdb::ContractsController).to receive(:render).and_return(true)
      end

      after do
        @account.clear_itam_powered_from_device42!
      end

      it 'calls Itam::Vendor.filter only once for multiple contracts with different vendors' do
        create_contract(d42_vendor_id: 1, current_data_attributes: { cost: '1000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })
        create_contract(d42_vendor_id: 2, current_data_attributes: { cost: '2000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })
        create_contract(d42_vendor_id: 3, current_data_attributes: { cost: '3000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })

        expect(Itam::Vendor).to receive(:filter) do |args|
          expect(args[:filters][:id]).to match_array([1, 2, 3])
          [vendor_one, vendor_two, vendor_three]
        end.once

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id]).to eq({ 1 => vendor_one, 2 => vendor_two, 3 => vendor_three })
      end

      it 'calls Itam::Vendor.filter only once even with 30 contracts (not 30 individual calls)' do
        contracts = Array.new(30) do |i|
          create_contract(
            d42_vendor_id: i + 1,
            current_data_attributes: {
              cost: "#{(i + 1) * 100}",
              start_date: Time.zone.today.strftime('%Y/%m/%d'),
              end_date: 1.year.from_now.strftime('%Y/%m/%d')
            }
          )
        end

        vendor_ids = contracts.map(&:d42_vendor_id)
        mock_vendors = Array.new(vendor_ids.size) { |i| double('Itam::Vendor', id: vendor_ids[i], vendor_id: vendor_ids[i].to_s, name: "Vendor #{vendor_ids[i]}") }

        expect(Itam::Vendor).to receive(:filter) do |args|
          expect(args[:filters][:id]).to match_array(vendor_ids)
          mock_vendors
        end.once

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id].keys.count).to eq(30)
      end

      it 'deduplicates vendor_ids before calling Itam::Vendor.filter' do
        create_contract(d42_vendor_id: 1, current_data_attributes: { cost: '1000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })
        create_contract(d42_vendor_id: 1, current_data_attributes: { cost: '2000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })
        create_contract(d42_vendor_id: 2, current_data_attributes: { cost: '3000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })

        expect(Itam::Vendor).to receive(:filter) do |args|
          expect(args[:filters][:id]).to match_array([1, 2])
          [vendor_one, vendor_two]
        end.once

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id]).to eq({ 1 => vendor_one, 2 => vendor_two })
      end

      it 'handles contracts with nil d42_vendor_id by compacting before filter call' do
        create_contract(d42_vendor_id: 1, current_data_attributes: { cost: '1000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })
        contract_with_nil = @account.cmdb_contracts.build(
          name: 'Contract with nil vendor',
          contract_id: "NIL-#{SecureRandom.hex(4)}",
          contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance],
          d42_vendor_id: nil,
          current_data_attributes: {
            cost: '500',
            start_date: Time.zone.today.strftime('%Y/%m/%d'),
            end_date: 1.year.from_now.strftime('%Y/%m/%d')
          }
        )
        contract_with_nil.save(validate: false)
        create_contract(d42_vendor_id: 2, current_data_attributes: { cost: '2000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })

        expect(Itam::Vendor).to receive(:filter) do |args|
          expect(args[:filters][:id]).to match_array([1, 2])
          [vendor_one, vendor_two]
        end.once

        get :index, format: 'html', params: { filter_name: 'all' }
      end

      it 'does not call Itam::Vendor.filter when all contracts have nil d42_vendor_id' do
        contract_with_nil = @account.cmdb_contracts.build(
          name: 'Contract with nil vendor 1',
          contract_id: "NIL-#{SecureRandom.hex(4)}",
          contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:maintenance],
          d42_vendor_id: nil,
          current_data_attributes: {
            cost: '500',
            start_date: Time.zone.today.strftime('%Y/%m/%d'),
            end_date: 1.year.from_now.strftime('%Y/%m/%d')
          }
        )
        contract_with_nil.save(validate: false)

        expect(Itam::Vendor).not_to receive(:filter)

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id]).to be_nil
      end

      it 'does not call preload_vendors_for_contracts when no contracts exist' do
        expect(Itam::Vendor).not_to receive(:filter)

        get :index, format: 'html', params: { filter_name: 'all' }
      end

      it 'builds @vendors_by_id hash with integer keys from vendor.id' do
        create_contract(d42_vendor_id: 1, current_data_attributes: { cost: '1000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })

        vendor_with_string_id = double('Itam::Vendor', id: '1', vendor_id: '1', name: 'Vendor One')
        expect(Itam::Vendor).to receive(:filter) do |args|
          expect(args[:filters][:id]).to eq([1])
          [vendor_with_string_id]
        end.once

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id].keys).to all(be_a(Integer))
        expect(assigns[:vendors_by_id][1]).to eq(vendor_with_string_id)
      end

      it 'does not call Itam::Vendor.find for individual contracts' do
        create_contract(d42_vendor_id: 1, current_data_attributes: { cost: '1000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })
        create_contract(d42_vendor_id: 2, current_data_attributes: { cost: '2000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })

        allow(Itam::Vendor).to receive(:filter).and_return([vendor_one, vendor_two])
        expect(Itam::Vendor).not_to receive(:find)

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id]).to eq({ 1 => vendor_one, 2 => vendor_two })
      end
    end

    context 'when itam_powered_from_device42 is disabled' do
      before do
        @account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?
        Cmdb::Contract.destroy_all
        allow_any_instance_of(Cmdb::ContractsController).to receive(:render).and_return(true)
      end

      it 'does not call Itam::Vendor.filter' do
        create_contract(vendor_id: vendor.id, current_data_attributes: { cost: '1000', start_date: Time.zone.today.strftime('%Y/%m/%d'), end_date: 1.year.from_now.strftime('%Y/%m/%d') })

        expect(Itam::Vendor).not_to receive(:filter)

        get :index, format: 'html', params: { filter_name: 'all' }

        expect(assigns[:vendors_by_id]).to be_nil
      end
    end
  end
end
