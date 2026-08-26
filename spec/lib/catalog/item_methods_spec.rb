# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Catalog::ItemMethods do
  include ControllerTestHelper
  let(:controller_class) do
    Class.new(ActionController::API) do
      include Catalog::ItemMethods
      attr_accessor :current_account
    end
  end
  let(:controller_instance) { controller_class.new }

  before do
    @account = Account.current
    @item = @account.catalog_items.active.first
    controller_instance.current_account = @account
  end

  context 'test find availability method' do
    let(:check_slot_params) do
      {
        check_slot: {
          from_date: '2024-10-23',
          from_time: '08:00',
          to_date: '2024-10-23',
          to_time: '16:00',
          location_id: 1
        }
      }
    end
    it 'returns availability as false when no asset is present and ci_type_id? is false' do
      allow(controller_instance).to receive(:params).and_return(check_slot_params)
      allow(controller_instance).to receive(:valid_fields_hash).and_return({
        location_id: 1,
        from_date: "2024-10-23 08:00:00",
        to_date: "2024-10-23 16:00:00"
      })
      controller_instance.instance_variable_set(:@item, @item)
      allow(@item).to receive(:ci_type_id?).and_return(false)
      allow(controller_instance).to receive(:render).and_return(true)
      controller_instance.find_availability
      expect(controller_instance.asset_scope(
        product_id: @item.product_id,
        ci_type_id: @item.ci_type_id,
        location_id: check_slot_params[:check_slot][:location_id],
        skip_asset_permission_check: true
      ).pluck(:config_item_id)).to eq([])
      expect(controller_instance).to have_received(:render).with(json: { availability: false })
    end
    it 'returns availability as false when no asset is present and ci_type_id? is true' do
      allow(controller_instance).to receive(:params).and_return(check_slot_params)
      allow(controller_instance).to receive(:valid_fields_hash).and_return({
        location_id: 1,
        from_date: "2024-10-23 08:00:00",
        to_date: "2024-10-23 16:00:00"
      })
      controller_instance.instance_variable_set(:@item, @item)
      allow(@item).to receive(:ci_type_id?).and_return(true)
      allow(controller_instance).to receive(:render).and_return(true)
      controller_instance.find_availability
      expect(controller_instance.asset_scope(
        product_id: @item.product_id,
        ci_type_id: @item.ci_type_id,
        location_id: check_slot_params[:check_slot][:location_id],
        skip_asset_permission_check: true
      ).pluck(:config_item_id)).to eq([])
      expect(controller_instance).to have_received(:render).with(json: { availability: false })
    end
  end

  describe '#fetch_loaner_assets' do
    context 'when device42 is enabled' do
      it 'should return only selected assets as an array of integers' do
        Account.current.enable_itam_powered_from_device42!
        d42_ci_response = { devices: [{ device_id: 1 }, { device_id: 2 }, { device_id: 3 }] }
        allow(RestClient::Request).to receive(:execute).and_return(
          double('response', code: 200, body: d42_ci_response.to_json)
        )

        controller_instance.instance_variable_set(:@item, @item)
        allow(controller_instance).to receive(:params).and_return(
          ActionController::Parameters.new(check_slot: { location_id: nil })
        )

        result = controller_instance.send(:fetch_loaner_assets)
        expect(result).to be_an(Array)
        expect(result).not_to include(a_kind_of(String))
      ensure
        Account.current.clear_itam_powered_from_device42!
      end

      it 'includes location_id in filter args when location_id is present' do
        Account.current.enable_itam_powered_from_device42!
        location_id = 10
        controller_instance.instance_variable_set(:@item, @item)
        allow(controller_instance).to receive(:params).and_return(
          ActionController::Parameters.new(check_slot: { location_id: location_id })
        )

        filter_args = controller_instance.send(:build_list_loaner_device_args, @item, { location_id: location_id })
        expect(filter_args[:filter]).to include(location_id: location_id.to_i)
      ensure
        Account.current.clear_itam_powered_from_device42!
      end

      it 'excludes location_id from filter args when location_id is not present' do
        Account.current.enable_itam_powered_from_device42!
        controller_instance.instance_variable_set(:@item, @item)
        allow(controller_instance).to receive(:params).and_return(
          ActionController::Parameters.new(check_slot: { location_id: nil })
        )

        filter_args = controller_instance.send(:build_list_loaner_device_args, @item, { location_id: nil })
        expect(filter_args[:filter]).not_to have_key(:location_id)
      ensure
        Account.current.clear_itam_powered_from_device42!
      end
    end
  end

  describe '#construct_applicable_to_workspace_id' do
    context 'when account mode is msp', account_mode: :msp do
      context 'when msp client acl is enabled' do
        let(:agent) { add_test_agent(@account) }

        before do
          allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
          allow(User).to receive(:current).and_return(agent)
        end

        it 'returns the applicable to workspace id' do
          expect(controller_instance.send(:construct_applicable_to_workspace_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, true)).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
        end

        context 'when current user is not present' do
          before do
            allow(User).to receive(:current).and_return(nil)
          end

          it 'returns the applicable to workspace id' do
            expect(controller_instance.send(:construct_applicable_to_workspace_id, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, true)).to eq([Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
          end
        end
      end
    end
  end

  describe '#find_availability with assets present' do
    let(:slot_params) do
      {
        check_slot: {
          from_date: '2024-10-23',
          from_time: '08:00',
          to_date: '2024-10-23',
          to_time: '16:00',
          location_id: 1
        }
      }
    end

    let(:parsed_slot) do
      {
        location_id: 1,
        from_date: '2024-10-23 08:00:00',
        to_date: '2024-10-23 16:00:00'
      }
    end

    before do
      controller_instance.instance_variable_set(:@item, @item)
      allow(controller_instance).to receive(:render).and_return(true)
    end

    context 'when some assets are available immediately' do
      before do
        allow(controller_instance).to receive(:params).and_return(slot_params)
        allow(controller_instance).to receive(:valid_fields_hash).and_return(parsed_slot)
        allow(controller_instance).to receive(:fetch_loaner_assets).and_return([101, 102])
        allow(controller_instance).to receive(:reserved_assets_for).and_return([102])
      end

      it 'renders availability true with the first available asset id' do
        controller_instance.find_availability
        expect(controller_instance).to have_received(:render).with(
          json: { availability: true, values: nil, temp_id: 101 }
        )
      end
    end

    context 'when all assets are reserved with no alternative single-day slots' do
      let(:cmdb_scope) { double('cmdb_scope') }
      let(:query_result) { double('query_result') }

      before do
        allow(controller_instance).to receive(:params).and_return(slot_params)
        allow(controller_instance).to receive(:valid_fields_hash).and_return(parsed_slot)
        allow(controller_instance).to receive(:fetch_loaner_assets).and_return([101, 102])
        allow(controller_instance).to receive(:reserved_assets_for).and_return([101, 102])
        allow(@account).to receive(:cmdb_requests).and_return(cmdb_scope)
        allow(cmdb_scope).to receive(:where).and_return(query_result)
        allow(query_result).to receive(:select).and_return(query_result)
        allow(query_result).to receive(:order).and_return([])
      end

      it 'renders availability false' do
        controller_instance.find_availability
        expect(controller_instance).to have_received(:render).with(
          json: { availability: false }
        )
      end
    end

    context 'when checking multi-day availability' do
      let(:multi_day_params) do
        {
          check_slot: {
            from_date: '2024-10-23',
            from_time: '08:00',
            to_date: '2024-10-25',
            to_time: '16:00',
            location_id: 1
          }
        }
      end

      let(:multi_day_parsed) do
        {
          location_id: 1,
          from_date: '2024-10-23 08:00:00',
          to_date: '2024-10-25 16:00:00'
        }
      end

      let(:cmdb_scope) { double('cmdb_scope') }
      let(:where_chain) { double('where_chain') }

      before do
        allow(controller_instance).to receive(:params).and_return(multi_day_params)
        allow(controller_instance).to receive(:valid_fields_hash).and_return(multi_day_parsed)
        allow(controller_instance).to receive(:fetch_loaner_assets).and_return([101, 102])
        allow(controller_instance).to receive(:reserved_assets_for).and_return([101, 102])
        allow(@account).to receive(:cmdb_requests).and_return(cmdb_scope)
        allow(cmdb_scope).to receive(:where).and_return(where_chain)
        allow(where_chain).to receive(:uniq).and_return(where_chain)
        allow(where_chain).to receive(:pluck).with(:item_id).and_return([])
        allow(controller_instance).to receive(:conflicting_asset_requests).and_return([])
      end

      it 'enters the multi-day branch and calls conflicting_asset_requests' do
        controller_instance.find_availability
        expect(controller_instance).to have_received(:conflicting_asset_requests)
        expect(controller_instance).to have_received(:render).with(
          json: { availability: false }
        )
      end
    end
  end

  describe '#reserved_assets_for' do
    let(:from_time) { Time.zone.parse('2024-10-23 08:00:00') }
    let(:to_time) { Time.zone.parse('2024-10-23 16:00:00') }
    let(:selected_assets) { [101, 102] }
    let(:condition) { "requestable_type = 'Catalog::RequestedItem' and item_id in (?) and from_date < ? && to_date > ?" }
    let(:cmdb_scope) { double('cmdb_scope') }
    let(:where_result) { double('where_result') }
    let(:distinct_result) { double('distinct_result') }

    before do
      allow(@account).to receive(:cmdb_requests).and_return(cmdb_scope)
      allow(cmdb_scope).to receive(:where).and_return(where_result)
      allow(where_result).to receive(:distinct).and_return(distinct_result)
      allow(distinct_result).to receive(:pluck).with(:item_id).and_return([101])
    end

    context 'when itam_powered_from_device42 is enabled' do
      before { Account.current.enable_itam_powered_from_device42! }
      after { Account.current.clear_itam_powered_from_device42! }

      it 'queries using build_availability_condition and returns reserved asset ids' do
        expected_condition = controller_instance.send(:build_availability_condition)
        result = controller_instance.send(:reserved_assets_for, selected_assets, from_time, to_time, condition)

        expect(cmdb_scope).to have_received(:where).with(
          [expected_condition, selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, to_time, from_time]
        )
        expect(result).to eq([101])
      end
    end

    context 'when itam_powered_from_device42 is disabled' do
      it 'queries using the provided condition and returns reserved asset ids' do
        result = controller_instance.send(:reserved_assets_for, selected_assets, from_time, to_time, condition)

        expect(cmdb_scope).to have_received(:where).with(
          [condition, selected_assets, to_time, from_time]
        )
        expect(result).to eq([101])
      end
    end
  end

  describe '#build_availability_condition' do
    it 'returns the expected SQL condition string' do
      expected = "requestable_type = 'Catalog::RequestedItem' and item_id in (?) and item_type = ? and from_date < ? && to_date > ?"
      expect(controller_instance.send(:build_availability_condition)).to eq(expected)
    end
  end

  describe '#conflicting_catalog_requests_condition' do
    it 'returns the expected SQL condition string' do
      expected = "requestable_type = 'Catalog::RequestedItem' && item_id in (?) and item_type = ? and (to_date >= ? and to_date <= ?) ||  (from_date >= ? && from_date <= ?)"
      expect(controller_instance.send(:conflicting_catalog_requests_condition)).to eq(expected)
    end
  end

  describe '#conflicting_asset_requests' do
    let(:from_time) { Time.zone.parse('2024-10-23 08:00:00') }
    let(:to_time) { Time.zone.parse('2024-10-25 16:00:00') }
    let(:end_of_day) { from_time + 1.day }
    let(:selected_assets) { [101, 102] }
    let(:cmdb_scope) { double('cmdb_scope') }
    let(:select_scope) { double('select_scope') }
    let(:order_scope) { double('order_scope') }
    let(:where_result) { double('where_result') }

    before do
      allow(@account).to receive(:cmdb_requests).and_return(cmdb_scope)
      allow(cmdb_scope).to receive(:select).with([:from_date, :to_date, :item_id]).and_return(select_scope)
      allow(select_scope).to receive(:order).with([:item_id, :from_date]).and_return(order_scope)
      allow(order_scope).to receive(:where).and_return(where_result)
    end

    context 'when itam_powered_from_device42 is enabled' do
      before { Account.current.enable_itam_powered_from_device42! }
      after { Account.current.clear_itam_powered_from_device42! }

      it 'queries using conflicting_catalog_requests_condition' do
        expected_condition = controller_instance.send(:conflicting_catalog_requests_condition)
        result = controller_instance.send(:conflicting_asset_requests, selected_assets, from_time, to_time, end_of_day)

        expect(order_scope).to have_received(:where).with(
          [expected_condition, selected_assets, Itam::Cmdb::Request.cmdb_request_devices_item_type, from_time, end_of_day, to_time, to_time + 1.day]
        )
        expect(result).to eq(where_result)
      end
    end

    context 'when itam_powered_from_device42 is disabled' do
      it 'queries using non_device_conflicting_requests_condition' do
        expected_condition = controller_instance.send(:non_device_conflicting_requests_condition)
        result = controller_instance.send(:conflicting_asset_requests, selected_assets, from_time, to_time, end_of_day)

        expect(order_scope).to have_received(:where).with(
          [expected_condition, selected_assets, from_time, end_of_day, to_time, to_time + 1.day]
        )
        expect(result).to eq(where_result)
      end
    end
  end

  describe '#non_device_conflicting_requests_condition' do
    it 'returns the expected SQL condition string' do
      expected = "requestable_type = 'Catalog::RequestedItem' AND item_id in (?) AND ((to_date >= ? AND to_date <= ?) OR (from_date >= ? AND from_date <= ?))"
      expect(controller_instance.send(:non_device_conflicting_requests_condition)).to eq(expected)
    end
  end
end
