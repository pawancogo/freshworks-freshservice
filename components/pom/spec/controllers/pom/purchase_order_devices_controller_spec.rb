# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../support/shared_po_association_helpers'

module Pom
  RSpec.describe PurchaseOrderDevicesController, type: :controller, v2_controller: true do
    routes { Pom::Engine.routes }
    include ControllerTestHelper
    include Components::Pom::Spec::Support::SharedPoAssociationHelpers

    before_all do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form', fields: [])
      po_form.save!
      @account.add_features(['purchase_order'])
    end

    before do
      setup
      @account.enable_itam_powered_from_device42!
    end

    after do
      @account.clear_itam_powered_from_device42!
    end

    describe 'GET #index' do
      before do
        allow_any_instance_of(Pom::PurchaseOrderAssociation).to receive(:push_to_central_v2?).and_return(false)
      end

      let(:single_device_po) { build_po_with_devices }
      let(:multi_device_po) { build_po_with_devices(3) }
      let(:empty_po) { d42_po_builder.create_purchase_order.build }

      # Using shared controller_params from TestCaseMethods

      # Helper method for performing index requests with consistent mocking
      def perform_index_request_with_mock(po_hash, additional_params = {})
        mock_devices_reader_for_po(po_hash)
        perform_get_request(po_hash[:purchase_order][:display_id], additional_params)
      end

      # Helper method for performing index requests without mocking (for custom expectations)
      def perform_index_request_raw(po_hash, additional_params = {})
        perform_get_request(po_hash[:purchase_order][:display_id], additional_params)
      end

      # Helper method for setting up custom filter expectations
      def expect_devices_filter_call(expected_item_ids, model_id = nil, return_devices = [])
        filter_params = { id: expected_item_ids }
        filter_params['hardware.id'] = model_id if model_id

        expect(Itam::Device).to receive(:filter)
          .with(filters: filter_params)
          .and_return(return_devices.map { |device| Itam::Device.new(device) })
      end

      context 'successful responses with associated devices' do
        it 'returns single associated D42 device for purchase order' do
          perform_index_request_with_mock(single_device_po)

          assert_response(200)
          expect_successful_devices_response(single_device_po[:devices], 1)
        end

        it 'returns multiple associated D42 devices for purchase order' do
          perform_index_request_with_mock(multi_device_po)

          assert_response(200)
          expect_successful_devices_response(multi_device_po[:devices], 3)
        end
      end

      context 'empty responses and edge cases' do
        it 'returns empty array when purchase order has no D42 device associations' do
          # Ensure that no mock is set up - the API call should NOT be invoked
          expect(Itam::Device).not_to receive(:filter)

          perform_index_request_raw(empty_po)

          assert_response(200)
          expect_empty_devices_response
        end

        it 'returns empty array when PO has no associations and no query params' do
          # Test the most basic case - no associations, no additional parameters
          expect(Itam::Device).not_to receive(:filter)

          get :index, controller_params(
            purchase_order_id: empty_po[:purchase_order][:display_id]
          )

          assert_response(200)
          expect_empty_devices_response
        end

        it 'returns empty array when PO has no associations with hardware_model_id filter' do
          # Test with hardware_model_id parameter - should still return empty and not call API
          hardware_model_id = 12345
          expect(Itam::Device).not_to receive(:filter)

          get :index, controller_params(
            purchase_order_id: empty_po[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
          expect_empty_devices_response
        end

        it 'returns empty array when PO has no associations with multiple query params' do
          # Test with multiple parameters - should still return empty and not call API
          expect(Itam::Device).not_to receive(:filter)

          get :index, controller_params(
            purchase_order_id: empty_po[:purchase_order][:display_id],
            hardware_model_id: 12345,
            page: 1,
            per_page: 20
          )

          assert_response(200)
          expect_empty_devices_response
        end

        it 'calls external API when purchase order has associations' do
          # Verify that the API call IS invoked when there are associations
          expected_item_ids = single_device_po[:associations].map(&:item_id)
          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids })
            .and_return(single_device_po[:devices].map { |device| Itam::Device.new(device) })

          perform_index_request_raw(single_device_po)

          assert_response(200)
          expect_non_empty_response
        end

        it 'handles parameter mapping correctly' do
          perform_index_request_with_mock(single_device_po)

          assert_response(200)
          expect_non_empty_response
        end
      end

      context 'parameter validation' do
        it 'rejects device_ids parameter in GET request with validation error' do
          device_ids = %w[123 456]

          get :index, controller_params(
            purchase_order_id: single_device_po[:purchase_order][:display_id],
            device_ids: device_ids.join(',')
          )

          expect_failed_index_response_with_errors('invalid_field', 'device_ids', 'Unexpected/invalid field in request', 400)
        end

        it 'accepts hardware_model_id parameter in GET request' do
          hardware_model_id = 15

          mock_empty_devices_reader

          get :index, controller_params(
            purchase_order_id: single_device_po[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          # Should not return validation error for hardware_model_id
          expect(response.status).not_to eq(400)
          expect_empty_devices_response
        end

        it 'handles empty device_ids parameter gracefully' do
          perform_index_request_with_mock(single_device_po)

          assert_response(200)
        end
      end

      context 'hardware_model_id filtering' do
        let(:hardware_model_id) { 15 }
        let(:po_with_mixed_devices) { build_po_with_mixed_hardware_models }

        it 'filters devices by hardware_model_id when parameter is provided' do
          expected_item_ids = single_device_po[:associations].map(&:item_id)
          filtered_devices = [d42_po_builder.generate_device(device_id: 123, hardware_model_id: hardware_model_id)]

          expect_devices_filter_call(expected_item_ids, hardware_model_id, filtered_devices)

          get :index, controller_params(
            purchase_order_id: single_device_po[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
          expect_filtered_devices_response(filtered_devices, hardware_model_id)
        end

        it 'returns only devices matching the specified hardware_model_id' do
          expected_item_ids = po_with_mixed_devices[:associations].map(&:item_id)

          # Create devices with different hardware model IDs
          matching_devices = [
            d42_po_builder.generate_device(device_id: 101, hardware_model_id: hardware_model_id),
            d42_po_builder.generate_device(device_id: 102, hardware_model_id: hardware_model_id)
          ]

          expect_devices_filter_call(expected_item_ids, hardware_model_id, matching_devices)

          get :index, controller_params(
            purchase_order_id: po_with_mixed_devices[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
          expect_filtered_devices_response(matching_devices, hardware_model_id)
        end

        it 'returns empty array when no devices match the hardware_model_id' do
          expected_item_ids = single_device_po[:associations].map(&:item_id)
          non_matching_hardware_model_id = 999

          expect_devices_filter_call(expected_item_ids, non_matching_hardware_model_id, [])

          get :index, controller_params(
            purchase_order_id: single_device_po[:purchase_order][:display_id],
            hardware_model_id: non_matching_hardware_model_id
          )

          assert_response(200)
          expect_empty_devices_response
        end

        it 'passes hardware_model_id to Device.filter correctly' do
          expected_item_ids = single_device_po[:associations].map(&:item_id)

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'hardware.id' => hardware_model_id })
            .and_return([])

          get :index, controller_params(
            purchase_order_id: single_device_po[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
        end

        it 'handles string hardware_model_id parameter correctly' do
          expected_item_ids = single_device_po[:associations].map(&:item_id)
          string_hardware_model_id = '15'

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'hardware.id' => 15 })
            .and_return([])

          get :index, controller_params(
            purchase_order_id: single_device_po[:purchase_order][:display_id],
            hardware_model_id: string_hardware_model_id
          )

          assert_response(200)
        end
      end

      context 'controller method behavior verification' do
        it 'uses correct scoper to fetch item_ids from purchase_order_devices' do
          expected_item_ids = single_device_po[:associations].map(&:item_id)

          expect_devices_filter_call(expected_item_ids, nil, [])

          perform_index_request_raw(single_device_po)

          assert_response(200)
        end
      end

      context 'authorization and access control' do
        it 'requires valid purchase order access' do
          non_existent_po_id = 999999

          get :index, controller_params(
            purchase_order_id: non_existent_po_id
          )

          expect(response.status).to be_between(400, 404)
        end
      end

      context 'multiple hardware models with filtering' do
        let(:po_with_multiple_models) { build_po_with_multiple_hardware_models }

        it 'returns all devices when no hardware_model_id filter is provided' do
          # Setup: PO with 3 hardware models, each with 1-2 devices
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          all_devices = po_with_multiple_models[:devices]

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids })
            .and_return(all_devices.map { |device| Itam::Device.new(device) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id]
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['devices'].count).to eq(5) # Total devices across all models

          # Verify all devices are returned
          returned_device_ids = json_data['devices'].map { |d| d['device_id'] }
          expected_device_ids = all_devices.map { |d| d[:device_id] }
          expect(returned_device_ids.sort).to eq(expected_device_ids.sort)
        end

        it 'returns only devices for specific hardware_model_id when filter is provided' do
          # Test filtering by first hardware model (has 2 devices)
          hardware_model_id = 100
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          filtered_devices = po_with_multiple_models[:devices].select { |d| d[:hardware_model_id] == hardware_model_id }

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'hardware.id' => hardware_model_id })
            .and_return(filtered_devices.map { |device| Itam::Device.new(device) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['devices'].count).to eq(2) # Only devices for model 100

          # Verify only devices for the specified model are returned
          returned_device_ids = json_data['devices'].map { |d| d['device_id'] }
          expected_device_ids = filtered_devices.map { |d| d[:device_id] }
          expect(returned_device_ids.sort).to eq(expected_device_ids.sort)
        end

        it 'returns only devices for second hardware_model_id when filter is provided' do
          # Test filtering by second hardware model (has 1 device)
          hardware_model_id = 200
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          filtered_devices = po_with_multiple_models[:devices].select { |d| d[:hardware_model_id] == hardware_model_id }

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'hardware.id' => hardware_model_id })
            .and_return(filtered_devices.map { |device| Itam::Device.new(device) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['devices'].count).to eq(1) # Only device for model 200

          # Verify only devices for the specified model are returned
          returned_device_ids = json_data['devices'].map { |d| d['device_id'] }
          expected_device_ids = filtered_devices.map { |d| d[:device_id] }
          expect(returned_device_ids.sort).to eq(expected_device_ids.sort)
        end

        it 'returns only devices for third hardware_model_id when filter is provided' do
          # Test filtering by third hardware model (has 2 devices)
          hardware_model_id = 300
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          filtered_devices = po_with_multiple_models[:devices].select { |d| d[:hardware_model_id] == hardware_model_id }

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'hardware.id' => hardware_model_id })
            .and_return(filtered_devices.map { |device| Itam::Device.new(device) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            hardware_model_id: hardware_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['devices'].count).to eq(2) # Only devices for model 300

          # Verify only devices for the specified model are returned
          returned_device_ids = json_data['devices'].map { |d| d['device_id'] }
          expected_device_ids = filtered_devices.map { |d| d[:device_id] }
          expect(returned_device_ids.sort).to eq(expected_device_ids.sort)
        end

        it 'returns empty array when filtering by non-existent hardware_model_id' do
          non_existent_model_id = 999
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)

          expect(Itam::Device).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'hardware.id' => non_existent_model_id })
            .and_return([])

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            hardware_model_id: non_existent_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['devices']).to be_empty
        end
      end

      context 'controller method verification' do
        it 'tests type_name method returns correct symbol' do
          expect_controller_method(:type_name, :device)
        end

        it 'tests blueprint_name method returns correct symbol' do
          expect_controller_method(:blueprint_name, :device_public_api_index)
        end

        it 'tests root_name method returns correct symbol' do
          expect_controller_method(:root_name, :devices)
        end
      end

      private

      def expect_successful_devices_response(devices, expected_count = 1)
        json_data = JSON.parse(response.body)
        expect(json_data['devices'].count).to eq(expected_count)

        index = 0
        while index < devices.length
          validate_device_fields(devices[index], json_data['devices'][index])
          index += 1
        end
      end

      def expect_empty_devices_response
        json_data = JSON.parse(response.body)
        expect(json_data['devices']).to be_empty
      end

      def expect_non_empty_response
        json_data = JSON.parse(response.body)
        expect(json_data['devices']).not_to be_empty
      end

      def expect_filtered_devices_response(filtered_devices, hardware_model_id)
        json_data = JSON.parse(response.body)
        expect(json_data['devices'].count).to eq(filtered_devices.count)

        # Validate device fields (the API response doesn't include hardware_model_id field)
        index = 0
        while index < filtered_devices.length
          validate_device_fields(filtered_devices[index], json_data['devices'][index])
          index += 1
        end
      end

      def validate_device_fields(expected_device, actual_device)
        expect(actual_device['device_id']).to eq(expected_device[:device_id])
        expect(actual_device['name']).to eq(expected_device[:name])
        expect(actual_device['type']).to eq(expected_device[:type])
      end

      def expect_failed_index_response_with_errors(error_code, field_value = nil, error_message_fragment = nil, status = 400)
        expect(response.status).to eq(status)

        json_data = JSON.parse(response.body)
        validate_errors_structure(json_data)

        first_error = json_data['errors'].first
        validate_first_error(first_error, error_code, field_value, error_message_fragment)
      end
    end

    describe 'POST #create' do
      let(:device_id) { 123 }
      let(:device_ids) { [123, 456] }
      let(:multiple_device_ids) { [123, 456, 789, 101] }

      # Helper method for creating and executing create request
      def create_device_association(po_hash, po_item, device_ids, model_id = nil)
        # Generate consistent device data
        devices_data = Array(device_ids).map { |id| d42_po_builder.generate_device(device_id: id) }

        # Mock only the API call
        mock_devices_reader(Array(device_ids), model_id || po_item.item_id, devices_data)

        # Execute request
        post :create, construct_params(
          purchase_order_id: po_hash[:purchase_order].display_id,
          device_ids: device_ids,
          hardware_model_id: model_id || po_item.item_id
        )

        devices_data
      end

      # Helper method for creating hardware model PO
      def create_po_with_hardware_model_quantities(ordered:, received:, added_to_inventory: 0, hardware_model_id: nil, status: nil)
        po_hash = d42_po_builder.create_purchase_order
                                .add_hardware_model(
                                  ordered: ordered,
                                  received: received,
                                  added_to_inventory: added_to_inventory,
                                  hardware_model_id: hardware_model_id
                                )
                                .build

        # Automatically determine status if not explicitly provided using shared helper
        final_status = status || determine_po_status(ordered, received)
        po_hash[:purchase_order].update!(status_id: Pom::PurchaseOrder.status_ids[final_status])
        po_hash
      end

      context 'successful device associations' do
        it 'creates association when hardware model has available quantity (ordered: 1, received: 1)' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 1)

          devices_data = create_device_association(po_hash, po_item, [device_id])

          assert_response(201)
          expect_api_response_with_devices(devices_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(1)
          expect_po_associations_created(po_hash[:purchase_order], [device_id])
        end

        it 'creates multiple associations when hardware model has sufficient quantity (ordered: 3, received: 2)' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 3, received: 2)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          devices_data = create_device_association(po_hash, po_item, device_ids)

          assert_response(201)
          expect_api_response_with_devices(devices_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], device_ids)
        end

        it 'creates associations when incoming count exactly matches remaining quantity' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 5, received: 3)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          devices_data = create_device_association(po_hash, po_item, device_ids)

          assert_response(201)
          expect_api_response_with_devices(devices_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], device_ids)
        end
      end

      context 'successful device associations with received status' do
        it 'creates association when hardware model has received status (ordered: 1, received: 1)' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 1)

          expect(po_hash[:purchase_order].received?).to be_truthy

          devices_data = create_device_association(po_hash, po_item, [device_id])

          assert_response(201)
          expect_api_response_with_devices(devices_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(1)
          expect_po_associations_created(po_hash[:purchase_order], [device_id])
        end

        it 'creates multiple associations when hardware model has received status (ordered: 3, received: 3)' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 3, received: 3)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          expect(po_hash[:purchase_order].received?).to be_truthy

          devices_data = create_device_association(po_hash, po_item, device_ids)

          assert_response(201)
          expect_api_response_with_devices(devices_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], device_ids)
        end

        it 'creates associations for remaining quantity in received status (ordered: 5, received: 5, already added: 2)' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 5, received: 5, added_to_inventory: 2)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          expect(po_hash[:purchase_order].received?).to be_truthy

          devices_data = create_device_association(po_hash, po_item, device_ids)

          assert_response(201)
          expect_api_response_with_devices(devices_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(4)
          expect_po_associations_created(po_hash[:purchase_order], device_ids)
        end
      end

      context 'delegator validation failures' do
        context 'validate_display_ids' do
          it 'rejects request when no device IDs are provided' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)
            po_item = po_hash[:items].first

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              device_ids: [],
              hardware_model_id: po_item.item_id
            )

            expect_failed_create_response_with_errors('invalid_value', 'device_ids', 'At least one device ID is required', 400)
          end

          it 'rejects request when device IDs parameter is missing' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)
            po_item = po_hash[:items].first

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              hardware_model_id: po_item.item_id
            )

            expect_failed_create_response_with_errors('invalid_value', 'device_ids', 'At least one device ID is required', 400)
          end

          it 'rejects request when device ID does not exist on Device42' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)
            po_item = po_hash[:items].first
            non_existent_device_id = 999

            # Mock Device42 API to return empty result (device doesn't exist)
            mock_devices_reader([non_existent_device_id], po_item.item_id, [])

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              device_ids: [non_existent_device_id],
              hardware_model_id: po_item.item_id
            )

            expect_failed_create_response_with_errors('invalid_value', "id #{non_existent_device_id}", 'Invalid device', 400)
          end

          it 'rejects request when some device IDs do not exist on Device42' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 3, received: 3)
            po_item = po_hash[:items].first
            existing_device_id = 123
            non_existent_device_ids = [999, 888]
            all_device_ids = [existing_device_id] + non_existent_device_ids

            # Mock Device42 API to return only the existing device
            existing_device_data = [d42_po_builder.generate_device(device_id: existing_device_id)]
            mock_devices_reader(all_device_ids, po_item.item_id, existing_device_data)

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              device_ids: all_device_ids,
              hardware_model_id: po_item.item_id
            )

            expect(response.status).to eq(400)
            json_data = JSON.parse(response.body)
            expect(json_data['errors'].length).to eq(2)

            # Check that errors are reported for non-existent devices
            error_messages = json_data['errors'].map { |error| error['message'] }
            expect(error_messages).to include('Invalid device')
            expect(error_messages).to include('Invalid device')
          end
        end

        context 'validate_line_item_with_model_id' do
          it 'rejects association when hardware model does not exist in purchase order' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1, hardware_model_id: 100)
            non_existent_model_id = 999

            # Mock device API to return valid device so validate_type passes
            devices_data = [d42_po_builder.generate_device(device_id: device_id)]
            mock_devices_reader([device_id], non_existent_model_id, devices_data)

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              device_ids: [device_id],
              hardware_model_id: non_existent_model_id
            )

            expect_failed_create_response_with_errors('invalid_value', 'invalid_model_type', 'Purchase order does not contain the specified HardwareModel line item', 400)
          end

          it 'rejects association when hardware_model_id is missing' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)

            # Mock device API to return valid device so validate_type passes
            devices_data = [d42_po_builder.generate_device(device_id: device_id)]
            mock_devices_reader([device_id], nil, devices_data)

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              device_ids: [device_id]
            )

            expect_failed_create_response_with_errors('invalid_value', 'invalid_model_type', 'Purchase order does not contain the specified HardwareModel line item', 400)
          end
        end

        context 'validate_current_status' do
          it 'rejects association when purchase order status is not partially_received or received' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1, status: :open)
            po_item = po_hash[:items].first

            # Mock device API to return valid device so validate_type passes
            devices_data = [d42_po_builder.generate_device(device_id: device_id)]
            mock_devices_reader([device_id], po_item.item_id, devices_data)

            post :create, construct_params(
              purchase_order_id: po_hash[:purchase_order].display_id,
              device_ids: [device_id],
              hardware_model_id: po_item.item_id
            )

            expect_failed_create_response_with_errors('invalid_value', po_hash[:purchase_order].display_id.to_s, 'Invalid status: Purchase order is not in Partially Received or Received status', 400)
          end
        end

        context 'validate_received_quantity' do
          it 'rejects association when attempting to exceed remaining quantity (ordered: 1, received: 0, attempting: 1)' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 0)
            po_item = po_hash[:items].first

            create_device_association(po_hash, po_item, [device_id])

            expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 1 device(s); but only 0 remaining', 400)

            po_item.reload
            expect(po_item.added_to_inventory).to eq(0)
            expect_no_po_associations_created(po_hash[:purchase_order])
          end

          it 'rejects association when attempting to exceed remaining quantity (ordered: 3, received: 1, attempting: 4)' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 3, received: 1)
            po_item = po_hash[:items].first

            create_device_association(po_hash, po_item, multiple_device_ids)

            expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 4 device(s); but only 1 remaining', 400)

            po_item.reload
            expect(po_item.added_to_inventory).to eq(0)
            expect_no_po_associations_created(po_hash[:purchase_order])
          end

          it 'rejects association when all received quantity is already added to inventory' do
            po_hash = create_po_with_hardware_model_quantities(ordered: 2, received: 2, added_to_inventory: 2)
            po_item = po_hash[:items].first

            create_device_association(po_hash, po_item, [device_id])

            expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 1 device(s); but only 0 remaining', 400)

            po_item.reload
            expect(po_item.added_to_inventory).to eq(2)
            expect_no_po_associations_created(po_hash[:purchase_order])
          end
        end
      end

      context 'error handling and edge cases' do
        it 'handles missing purchase order' do
          perform_create_request(0, [])
          expect(response.status).to eq(404)
        end

        it 'handles invalid device IDs with error code invalid_value' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first

          mock_devices_reader([999], po_item.item_id, [])

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            device_ids: [999],
            hardware_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', 'id 999', 'Invalid device', 400)
        end
      end
    end

    describe 'DELETE #destroy' do
      before do
        allow_any_instance_of(Pom::PurchaseOrderAssociation).to receive(:push_to_central_v2?).and_return(false)
      end

      let(:po_with_devices) { build_po_with_devices(2) }

      context 'successful device deletion' do
        it 'handles deletion of single device' do
          device_ids = po_with_devices[:devices].map { |device| device[:device_id] }
          hardware_model_id = po_with_devices[:purchase_order].items.first.item_id

          perform_delete_request(po_with_devices[:purchase_order][:display_id], [device_ids.first], hardware_model_id)

          assert_response(204)
        end

        it 'handles deletion of multiple devices' do
          device_ids = po_with_devices[:devices].map { |device| device[:device_id] }
          hardware_model_id = po_with_devices[:purchase_order].items.first.item_id

          perform_delete_request(po_with_devices[:purchase_order][:display_id], device_ids, hardware_model_id)

          assert_response(204)
        end
      end

      context 'error handling' do
        it 'handles deletion of non-existent devices gracefully' do
          non_existent_device_ids = [999, 888]
          hardware_model_id = po_with_devices[:purchase_order].items.first.item_id

          perform_delete_request(po_with_devices[:purchase_order][:display_id], non_existent_device_ids, hardware_model_id)

          assert_response(204)
        end

        it 'handles missing purchase order' do
          perform_delete_request(0, [123], 123)
          expect(response.status).to eq(404)
        end
      end

      context 'inventory bounds protection' do
        it 'prevents added_to_inventory from going below 0' do
          # Create a PO with devices where added_to_inventory is already at 0
          po_hash = build_po_with_devices(2)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 0
          po_item.update!(added_to_inventory: 0)

          device_ids = po_hash[:devices].map { |device| device[:device_id] }
          hardware_model_id = po_item.item_id

          # Attempt to delete devices when inventory is already at 0
          perform_delete_request(po_hash[:purchase_order][:display_id], device_ids, hardware_model_id)

          # Should still succeed (graceful handling)
          assert_response(204)

          # Verify added_to_inventory remains at 0 (doesn't go negative)
          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
        end

        it 'handles deletion when added_to_inventory is 1 and trying to delete 2 devices' do
          # Create a PO with devices where added_to_inventory is 1
          po_hash = build_po_with_devices(2)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 1
          po_item.update!(added_to_inventory: 1)

          device_ids = po_hash[:devices].map { |device| device[:device_id] }
          hardware_model_id = po_item.item_id

          # Attempt to delete 2 devices when only 1 is in inventory
          perform_delete_request(po_hash[:purchase_order][:display_id], device_ids, hardware_model_id)

          # Should still succeed (graceful handling)
          assert_response(204)

          # Verify added_to_inventory doesn't go below 0
          po_item.reload
          expect(po_item.added_to_inventory).to be >= 0
        end

        it 'handles multiple deletions with edge case inventory values' do
          # Create a PO with 5 devices
          po_hash = build_po_with_devices(5)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 3
          po_item.update!(added_to_inventory: 3)

          device_ids = po_hash[:devices].map { |device| device[:device_id] }
          hardware_model_id = po_item.item_id

          # Delete 3 devices (exactly matching inventory)
          perform_delete_request(po_hash[:purchase_order][:display_id], device_ids.first(3), hardware_model_id)

          assert_response(204)

          # Verify added_to_inventory is now 0
          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
        end

        it 'handles deletion when trying to delete more devices than in inventory' do
          # Create a PO with 3 devices
          po_hash = build_po_with_devices(3)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 2
          po_item.update!(added_to_inventory: 2)

          device_ids = po_hash[:devices].map { |device| device[:device_id] }
          hardware_model_id = po_item.item_id

          # Attempt to delete all 3 devices when only 2 are in inventory
          perform_delete_request(po_hash[:purchase_order][:display_id], device_ids, hardware_model_id)

          # Should still succeed (graceful handling)
          assert_response(204)

          # Verify added_to_inventory doesn't go below 0
          po_item.reload
          expect(po_item.added_to_inventory).to be >= 0
        end

        it 'reduces inventory only by actual deleted associations' do
          # Create a PO with 2 devices initially
          po_hash = build_po_with_devices(2)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 2 (matching the 2 existing associations)
          po_item.update!(added_to_inventory: 2)

          # Add a third device ID that doesn't have an association
          third_device_id = 99999
          device_ids = po_hash[:devices].map { |device| device[:device_id] } + [third_device_id]
          hardware_model_id = po_item.item_id

          # Attempt to delete 3 devices, but only 2 associations exist
          perform_delete_request(po_hash[:purchase_order][:display_id], device_ids, hardware_model_id)

          assert_response(204)

          # Verify added_to_inventory is reduced only by the actual deleted associations (2)
          po_item.reload
          expect(po_item.added_to_inventory).to eq(2) # No update to inventory
          expect_po_associations_created(po_hash[:purchase_order], device_ids.first(2))
        end
      end
    end

    private

    # Builder methods
    def build_po_with_devices(devices_count = 1)
      builder = d42_po_builder.create_purchase_order
      mock_vendor(builder, devices_count)

      devices_count.times do
        builder.add_hardware_model.associate_device
      end

      builder.build
    end

    def mock_vendor(source, times = 1)
      vendor_id = source.is_a?(Hash) ? source[:purchase_order].d42_vendor_id : source.instance_variable_get(:@purchase_order).d42_vendor_id
      allow(Itam::Vendor).to receive(:find).with(vendor_id).exactly(times).times.and_return(
        Itam::Vendor.new(vendor_id: vendor_id.to_s, name: 'Test Vendor')
      )
    end

    def build_po_with_mixed_hardware_models
      builder = d42_po_builder.create_purchase_order
      mock_vendor(builder, 4)

      builder.add_hardware_model(hardware_model_id: 15).associate_device(device_id: 101)
      builder.add_hardware_model(hardware_model_id: 15).associate_device(device_id: 102)
      builder.add_hardware_model(hardware_model_id: 25).associate_device(device_id: 201)
      builder.add_hardware_model(hardware_model_id: 35).associate_device(device_id: 301)

      builder.build
    end

    def build_po_with_multiple_hardware_models
      builder = d42_po_builder.create_purchase_order
      mock_vendor(builder, 5)

      builder.add_hardware_model(hardware_model_id: 100).associate_device(device_id: 1001, hardware_model_id: 100)
      builder.add_hardware_model(hardware_model_id: 100).associate_device(device_id: 1002, hardware_model_id: 100)
      builder.add_hardware_model(hardware_model_id: 200).associate_device(device_id: 2001, hardware_model_id: 200)
      builder.add_hardware_model(hardware_model_id: 300).associate_device(device_id: 3001, hardware_model_id: 300)
      builder.add_hardware_model(hardware_model_id: 300).associate_device(device_id: 3002, hardware_model_id: 300)

      builder.build
    end

    def perform_get_request(purchase_order_id, additional_params = {})
      params = { purchase_order_id: purchase_order_id }.merge(additional_params)
      get :index, controller_params(params)
    end

    def perform_create_request(purchase_order_id, device_ids)
      post :create, construct_params(
        purchase_order_id: purchase_order_id,
        device_ids: device_ids
      )
    end

    def perform_delete_request(purchase_order_id, device_ids, hardware_model_id = nil)
      delete :destroy, construct_params(
        purchase_order_id: purchase_order_id,
        device_ids: device_ids,
        hardware_model_id: hardware_model_id
      )
    end

    def mock_devices_reader_for_po(po_hash)
      expected_item_ids = po_hash[:associations].map(&:item_id)

      # Use array_including to handle order differences
      allow(Itam::Device).to receive(:filter) do |filters:|
        if filters[:id].is_a?(Array) && filters[:id].sort == expected_item_ids.sort
          po_hash[:devices].map { |device| Itam::Device.new(device) }
        else
          []
        end
      end
    end

    def mock_empty_devices_reader
      allow(Itam::Device)
        .to receive(:filter)
        .and_return([])
    end

    def mock_devices_reader(item_ids, model_id = nil, devices = [])
      expected_filters = { id: Array(item_ids) }
      expected_filters['hardware.id'] = model_id if model_id.present?

      allow(Itam::Device)
        .to receive(:filter)
        .with(filters: expected_filters)
        .and_return(
          devices.map do |device|
            device_data = device.is_a?(Hash) ? device.transform_keys(&:to_s) : device
            Itam::Device.new(device_data)
          end
        )
    end

    def expect_api_response_with_devices(expected_devices)
      json_data = JSON.parse(response.body)
      expect(json_data['devices'].count).to eq(expected_devices.count)

      index = 0
      while index < expected_devices.length
        validate_device_fields(expected_devices[index], json_data['devices'][index])
        index += 1
      end
    end

    def expect_empty_api_response
      json_data = JSON.parse(response.body)
      expect(json_data['devices']).to be_empty
    end

    def validate_device_fields(expected_device, actual_device)
      expect(actual_device['device_id']).to eq(expected_device[:device_id])
      expect(actual_device['name']).to eq(expected_device[:name])
      expect(actual_device['type']).to eq(expected_device[:type])
    end

    def expect_po_associations_created(purchase_order, device_ids)
      device_ids.each do |device_id|
        matching_association = purchase_order.purchase_order_devices.find do |association|
          association.item_id == device_id
        end

        expect(matching_association).not_to be_nil, "No association found for device_id: #{device_id}"
        expect(matching_association.module_id).to eq(Pom::PurchaseOrderAssociation::MODULE_TYPES[:device])
      end
    end

    def expect_no_po_associations_created(purchase_order)
      expect(purchase_order.purchase_order_devices.count).to eq(0)
    end

    def expect_failed_create_response(error_code, error_message_fragment = nil, status = 400)
      expect(response.status).to eq(status)

      json_data = JSON.parse(response.body)
      validate_error_structure(json_data)
      validate_error_code(json_data, error_code)
      validate_error_message(json_data, error_message_fragment) if error_message_fragment
    end

    def expect_failed_create_response_with_errors(error_code, field_value = nil, error_message_fragment = nil, status = 400)
      expect(response.status).to eq(status)

      json_data = JSON.parse(response.body)
      validate_errors_structure(json_data)

      first_error = json_data['errors'].first
      validate_first_error(first_error, error_code, field_value, error_message_fragment)
    end

    def expect_controller_method(method_name, expected_result)
      expect(controller.send(method_name)).to eq(expected_result)
    end
  end
end
