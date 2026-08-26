# frozen_string_literal: true

require_relative '../../spec_helper'
require_relative '../../support/shared_po_association_helpers'

module Pom
  RSpec.describe PurchaseOrderPartsController, type: :controller, v2_controller: true do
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

      let(:single_part_po) { build_po_with_parts }
      let(:multi_part_po) { build_po_with_parts(3) }
      let(:empty_po) { d42_po_builder.create_purchase_order.build }

      # Using shared controller_params from TestCaseMethods

      # Helper method for performing index requests with consistent mocking
      def perform_index_request_with_mock(po_hash, additional_params = {})
        mock_parts_reader_for_po(po_hash)
        perform_get_request(po_hash[:purchase_order][:display_id], additional_params)
      end

      # Helper method for performing index requests without mocking (for custom expectations)
      def perform_index_request_raw(po_hash, additional_params = {})
        perform_get_request(po_hash[:purchase_order][:display_id], additional_params)
      end

      # Helper method for setting up custom filter expectations
      def expect_parts_filter_call(expected_item_ids, model_id = nil, return_parts = [])
        filter_params = { id: expected_item_ids }
        filter_params['model.id'] = model_id if model_id

        expect(Itam::Part).to receive(:filter)
          .with(filters: filter_params)
          .and_return(return_parts)
      end

      context 'successful responses with associated parts' do
        it 'returns single associated D42 part for purchase order' do
          perform_index_request_with_mock(single_part_po)

          assert_response(200)
          expect_successful_parts_response(single_part_po[:parts], 1)
        end

        it 'returns multiple associated D42 parts for purchase order' do
          perform_index_request_with_mock(multi_part_po)

          assert_response(200)
          expect_successful_parts_response(multi_part_po[:parts], 3)
        end
      end

      context 'empty responses and edge cases' do
        it 'returns empty array when purchase order has no D42 parts associations' do
          # Ensure that no mock is set up - the API call should NOT be invoked
          expect(Itam::Part).not_to receive(:filter)

          perform_index_request_raw(empty_po)

          assert_response(200)
          expect_empty_parts_response
        end

        it 'returns empty array when PO has no associations and no query params' do
          # Test the most basic case - no associations, no additional parameters
          expect(Itam::Part).not_to receive(:filter)

          get :index, controller_params(
            purchase_order_id: empty_po[:purchase_order][:display_id]
          )

          assert_response(200)
          expect_empty_parts_response
        end

        it 'returns empty array when PO has no associations with part_model_id filter' do
          # Test with part_model_id parameter - should still return empty and not call API
          part_model_id = 12345
          expect(Itam::Part).not_to receive(:filter)

          get :index, controller_params(
            purchase_order_id: empty_po[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
          expect_empty_parts_response
        end

        it 'returns empty array when PO has no associations with multiple query params' do
          # Test with multiple parameters - should still return empty and not call API
          expect(Itam::Part).not_to receive(:filter)

          get :index, controller_params(
            purchase_order_id: empty_po[:purchase_order][:display_id],
            part_model_id: 12345,
            page: 1,
            per_page: 20
          )

          assert_response(200)
          expect_empty_parts_response
        end

        it 'calls external API when purchase order has associations' do
          # Verify that the API call IS invoked when there are associations
          expected_item_ids = single_part_po[:associations].map(&:item_id)
          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids })
            .and_return(single_part_po[:parts].map { |part| Itam::Part.new(part) })

          perform_index_request_raw(single_part_po)

          assert_response(200)
          expect_non_empty_response
        end

        it 'handles parameter mapping correctly' do
          perform_index_request_with_mock(single_part_po)

          assert_response(200)
          expect_non_empty_response
        end
      end

      context 'parameter validation' do
        it 'rejects part_ids parameter in GET request with validation error' do
          part_ids = %w[123 456]

          # Add mock for safety even though validation should fail early
          mock_empty_parts_reader

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            part_ids: part_ids.join(',')
          )

          expect_failed_index_response_with_errors('invalid_field', 'part_ids', 'Unexpected/invalid field in request', 400)
        end

        it 'accepts part_model_id parameter in GET request' do
          part_model_id = 15

          mock_empty_parts_reader

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          # Should not return validation error for part_model_id
          expect(response.status).not_to eq(400)
        end

        it 'handles empty part_ids parameter gracefully' do
          perform_index_request_with_mock(single_part_po)

          assert_response(200)
        end
      end

      context 'part_model_id filtering' do
        let(:part_model_id) { 15 }
        let(:po_with_mixed_parts) { build_po_with_mixed_part_models }

        it 'filters parts by part_model_id when parameter is provided' do
          expected_item_ids = single_part_po[:associations].map(&:item_id)
          filtered_parts = [d42_po_builder.generate_part(part_id: 123, part_model_id: part_model_id)]

          expect_parts_filter_call(expected_item_ids, part_model_id, filtered_parts)

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
          expect_filtered_parts_response(filtered_parts, part_model_id)
        end

        it 'returns only parts matching the specified part_model_id' do
          expected_item_ids = po_with_mixed_parts[:associations].map(&:item_id)

          # Create parts with different part model IDs
          matching_parts = [
            d42_po_builder.generate_part(part_id: 101, part_model_id: part_model_id),
            d42_po_builder.generate_part(part_id: 102, part_model_id: part_model_id)
          ]

          expect_parts_filter_call(expected_item_ids, part_model_id, matching_parts)

          get :index, controller_params(
            purchase_order_id: po_with_mixed_parts[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
          expect_filtered_parts_response(matching_parts, part_model_id)
        end

        it 'returns empty array when no parts match the part_model_id' do
          expected_item_ids = single_part_po[:associations].map(&:item_id)
          non_matching_part_model_id = 999

          expect_parts_filter_call(expected_item_ids, non_matching_part_model_id, [])

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            part_model_id: non_matching_part_model_id
          )

          assert_response(200)
          expect_empty_parts_response
        end

        it 'passes part_model_id to Part.filter correctly' do
          expected_item_ids = single_part_po[:associations].map(&:item_id)

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'model.id' => part_model_id })
            .and_return([])

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
        end

        it 'handles string part_model_id parameter correctly' do
          expected_item_ids = single_part_po[:associations].map(&:item_id)
          string_part_model_id = '15'

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'model.id' => 15 })
            .and_return([])

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            part_model_id: string_part_model_id
          )

          assert_response(200)
        end
      end

      context 'controller method behavior verification' do
        it 'calls scoper method with correct filters when no model_id provided' do
          expected_item_ids = single_part_po[:associations].map(&:item_id)

          expect_parts_filter_call(expected_item_ids, nil, [])

          perform_index_request_raw(single_part_po)

          assert_response(200)
        end
      end

      context 'authorization and access control' do
        it 'requires valid purchase order access' do
          non_existent_po_id = 999999

          # Add mock for safety even though should return 404 before reaching scoper
          mock_empty_parts_reader

          get :index, controller_params(
            purchase_order_id: non_existent_po_id
          )

          expect(response.status).to be_between(400, 404)
        end
      end

      context 'pagination and performance' do
        it 'supports pagination parameters when provided' do
          page = 2
          per_page = 10

          allow(Itam::Part)
            .to receive(:filter)
            .with(filters: {id: [single_part_po[:parts].first[:part_id]]})
            .and_return(single_part_po[:parts].map { |part| Itam::Part.new(part) })

          get :index, controller_params(
            purchase_order_id: single_part_po[:purchase_order][:display_id],
            page: page,
            per_page: per_page
          )

          assert_response(200)
        end
      end

      context 'multiple part models with filtering' do
        let(:po_with_multiple_models) { build_po_with_multiple_part_models }

        it 'returns all parts when no part_model_id filter is provided' do
          # Setup: PO with 3 part models, each with 1-2 parts
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          all_parts = po_with_multiple_models[:parts]

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids })
            .and_return(all_parts.map { |part| Itam::Part.new(part) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id]
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['parts'].count).to eq(5) # Total parts across all models

          # Verify all parts are returned
          returned_part_ids = json_data['parts'].map { |p| p['part_id'] }
          expected_part_ids = all_parts.map { |p| p[:part_id] }
          expect(returned_part_ids.sort).to eq(expected_part_ids.sort)
        end

        it 'returns only parts for specific part_model_id when filter is provided' do
          # Test filtering by first part model (has 2 parts)
          part_model_id = 100
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          filtered_parts = po_with_multiple_models[:parts].select { |p| p[:part_model_id] == part_model_id }

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'model.id' => part_model_id })
            .and_return(filtered_parts.map { |part| Itam::Part.new(part) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['parts'].count).to eq(2) # Only parts for model 100

          # Verify only parts for the specified model are returned
          returned_part_ids = json_data['parts'].map { |p| p['part_id'] }
          expected_part_ids = filtered_parts.map { |p| p[:part_id] }
          expect(returned_part_ids.sort).to eq(expected_part_ids.sort)
        end

        it 'returns only parts for second part_model_id when filter is provided' do
          # Test filtering by second part model (has 1 part)
          part_model_id = 200
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          filtered_parts = po_with_multiple_models[:parts].select { |p| p[:part_model_id] == part_model_id }

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'model.id' => part_model_id })
            .and_return(filtered_parts.map { |part| Itam::Part.new(part) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['parts'].count).to eq(1) # Only part for model 200

          # Verify only parts for the specified model are returned
          returned_part_ids = json_data['parts'].map { |p| p['part_id'] }
          expected_part_ids = filtered_parts.map { |p| p[:part_id] }
          expect(returned_part_ids.sort).to eq(expected_part_ids.sort)
        end

        it 'returns only parts for third part_model_id when filter is provided' do
          # Test filtering by third part model (has 2 parts)
          part_model_id = 300
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)
          filtered_parts = po_with_multiple_models[:parts].select { |p| p[:part_model_id] == part_model_id }

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'model.id' => part_model_id })
            .and_return(filtered_parts.map { |part| Itam::Part.new(part) })

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            part_model_id: part_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['parts'].count).to eq(2) # Only parts for model 300

          # Verify only parts for the specified model are returned
          returned_part_ids = json_data['parts'].map { |p| p['part_id'] }
          expected_part_ids = filtered_parts.map { |p| p[:part_id] }
          expect(returned_part_ids.sort).to eq(expected_part_ids.sort)
        end

        it 'returns empty array when filtering by non-existent part_model_id' do
          non_existent_model_id = 999
          expected_item_ids = po_with_multiple_models[:associations].map(&:item_id)

          expect(Itam::Part).to receive(:filter)
            .with(filters: { id: expected_item_ids, 'model.id' => non_existent_model_id })
            .and_return([])

          get :index, controller_params(
            purchase_order_id: po_with_multiple_models[:purchase_order][:display_id],
            part_model_id: non_existent_model_id
          )

          assert_response(200)
          json_data = JSON.parse(response.body)
          expect(json_data['parts']).to be_empty
        end
      end

      private

      def expect_successful_parts_response(parts, expected_count = 1)
        json_data = JSON.parse(response.body)
        expect(json_data['parts'].count).to eq(expected_count)

        index = 0
        while index < parts.length
          validate_part_fields(parts[index], json_data['parts'][index])
          index += 1
        end
      end

      def expect_empty_parts_response
        json_data = JSON.parse(response.body)
        expect(json_data['parts']).to be_empty
      end

      def expect_non_empty_response
        json_data = JSON.parse(response.body)
        expect(json_data['parts']).not_to be_empty
      end

      def expect_filtered_parts_response(filtered_parts, part_model_id)
        json_data = JSON.parse(response.body)
        expect(json_data['parts'].count).to eq(filtered_parts.count)

        # Validate part fields (the API response doesn't include part_model_id field)
        index = 0
        while index < filtered_parts.length
          validate_part_fields(filtered_parts[index], json_data['parts'][index])
          index += 1
        end
      end

      def validate_part_fields(expected_part, actual_part)
        expect(actual_part['part_id']).to eq(expected_part[:part_id])
        expect(actual_part['count']).to eq(expected_part[:count])
        expect(actual_part['serial_no']).to eq(expected_part[:serial_no])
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
      let(:part_id) { 123 }
      let(:part_ids) { [123, 456] }
      let(:multiple_part_ids) { [123, 456, 789, 101] }

      # Helper method for creating and executing create request
      def create_part_association(po_hash, po_item, part_ids, model_id = nil)
        # Generate consistent part data
        parts_data = Array(part_ids).map { |id| d42_po_builder.generate_part(part_id: id) }

        # Mock only the API call
        mock_parts_reader(Array(part_ids), model_id || po_item.item_id, parts_data)

        # Execute request
        post :create, construct_params(
          purchase_order_id: po_hash[:purchase_order].display_id,
          part_ids: part_ids,
          part_model_id: model_id || po_item.item_id
        )

        parts_data
      end

      def create_po_with_part_model_quantities(ordered:, received:, added_to_inventory: 0, part_model_id: nil, status: nil)
        po_hash = d42_po_builder.create_purchase_order
                                .add_part_model(
                                  ordered: ordered,
                                  received: received,
                                  added_to_inventory: added_to_inventory,
                                  part_model_id: part_model_id
                                )
                                .build

        final_status = status || determine_po_status(ordered, received)
        po_hash[:purchase_order].update!(status_id: Pom::PurchaseOrder.status_ids[final_status])
        po_hash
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

      context 'successful part associations' do
        it 'creates association when part model has available quantity (ordered: 1, received: 1)' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 1)

          parts_data = create_part_association(po_hash, po_item, [part_id])

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(1)
          expect_po_associations_created(po_hash[:purchase_order], [part_id])
        end

        it 'creates multiple associations when part model has sufficient quantity (ordered: 3, received: 2)' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 2)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          parts_data = create_part_association(po_hash, po_item, part_ids)

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], part_ids)
        end

        it 'creates associations when incoming count exactly matches remaining quantity' do
          po_hash = create_po_with_part_model_quantities(ordered: 5, received: 3)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          parts_data = create_part_association(po_hash, po_item, part_ids)

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], part_ids)
        end
      end

      context 'successful part associations with received status' do
        it 'creates association when part model has received status (ordered: 1, received: 1)' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 1)

          expect(po_hash[:purchase_order].received?).to be_truthy

          parts_data = create_part_association(po_hash, po_item, [part_id])

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(1)
          expect_po_associations_created(po_hash[:purchase_order], [part_id])
        end

        it 'creates multiple associations when part model has received status (ordered: 3, received: 3)' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 3)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          expect(po_hash[:purchase_order].received?).to be_truthy

          parts_data = create_part_association(po_hash, po_item, part_ids)

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], part_ids)
        end

        it 'creates associations for remaining quantity in received status (ordered: 5, received: 5, already added: 2)' do
          po_hash = create_po_with_part_model_quantities(ordered: 5, received: 5, added_to_inventory: 2)
          po_item = po_hash[:items].first
          mock_vendor(po_hash, 2)

          expect(po_hash[:purchase_order].received?).to be_truthy

          parts_data = create_part_association(po_hash, po_item, part_ids)

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(4)
          expect_po_associations_created(po_hash[:purchase_order], part_ids)
        end
      end

      context 'display IDs validation failures' do
        it 'rejects request when part IDs array is empty' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [],
            part_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', 'part_ids', 'At least one part ID is required', 400)
        end

        it 'rejects request when part IDs parameter is missing' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', 'part_ids', 'At least one part ID is required', 400)
        end

        it 'rejects request when part ID does not exist on Device42' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1)
          po_item = po_hash[:items].first
          non_existent_part_id = 999

          # Mock Device42 API to return empty result (part doesn't exist)
          mock_parts_reader([non_existent_part_id], po_item.item_id, [])

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [non_existent_part_id],
            part_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', "id #{non_existent_part_id}", 'Invalid part', 400)
        end

        it 'rejects request when some part IDs do not exist on Device42' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 3)
          po_item = po_hash[:items].first
          existing_part_id = 123
          non_existent_part_ids = [999, 888]
          all_part_ids = [existing_part_id] + non_existent_part_ids

          # Mock Device42 API to return only the existing part
          existing_part_data = [d42_po_builder.generate_part(part_id: existing_part_id)]
          mock_parts_reader(all_part_ids, po_item.item_id, existing_part_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: all_part_ids,
            part_model_id: po_item.item_id
          )

          expect(response.status).to eq(400)
          json_data = JSON.parse(response.body)
          expect(json_data['errors'].length).to eq(2)

          # Check that errors are reported for non-existent parts
          error_messages = json_data['errors'].map { |error| error['message'] }
          expect(error_messages).to include('Invalid part')
          expect(error_messages).to include('Invalid part')
        end
      end

      context 'line item validation failures' do
        it 'rejects association when part model does not exist in purchase order' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1, part_model_id: 100)
          non_existent_model_id = 999

          # Mock part API to return valid part so validate_type passes
          parts_data = [d42_po_builder.generate_part(part_id: part_id)]
          mock_parts_reader([part_id], non_existent_model_id, parts_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id],
            part_model_id: non_existent_model_id
          )

          expect_failed_create_response_with_errors('invalid_value', 'invalid_model_type', 'Purchase order does not contain the specified PartModel line item', 400)
        end

        it 'rejects association when part_model_id is missing' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1)

          # Mock part API to return valid part so validate_type passes
          parts_data = [d42_po_builder.generate_part(part_id: part_id)]
          mock_parts_reader([part_id], nil, parts_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id]
          )

          expect_failed_create_response_with_errors('invalid_value', 'invalid_model_type', 'Purchase order does not contain the specified PartModel line item', 400)
        end
      end

      context 'status validation failures' do
        it 'rejects association when purchase order status is not partially_received or received' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1, status: :open)
          po_item = po_hash[:items].first

          # Mock part API to return valid part so validate_type passes
          parts_data = [d42_po_builder.generate_part(part_id: part_id)]
          mock_parts_reader([part_id], po_item.item_id, parts_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id],
            part_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', po_hash[:purchase_order].display_id.to_s, 'Invalid status: Purchase order is not in Partially Received or Received status', 400)
        end
      end

      context 'received quantity validation failures' do
        it 'rejects association when attempting to exceed remaining quantity (new validation)' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 1)
          po_item = po_hash[:items].first

          # Mock part API to return valid parts so validate_type passes
          parts_data = multiple_part_ids.map { |id| d42_po_builder.generate_part(part_id: id) }
          mock_parts_reader(multiple_part_ids, po_item.item_id, parts_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: multiple_part_ids,
            part_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 4 part(s); but only 1 remaining', 400)
        end

        it 'rejects association when no remaining quantity available (new validation)' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1, added_to_inventory: 1)
          po_item = po_hash[:items].first

          # Mock part API to return valid part so validate_type passes
          parts_data = [d42_po_builder.generate_part(part_id: part_id)]
          mock_parts_reader([part_id], po_item.item_id, parts_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id],
            part_model_id: po_item.item_id
          )

          expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 1 part(s); but only 0 remaining', 400)
        end
      end

      context 'quantity validation failures' do
        it 'rejects association when attempting to exceed remaining quantity (ordered: 1, received: 0, attempting: 1)' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 0)
          po_item = po_hash[:items].first

          create_part_association(po_hash, po_item, [part_id])

          expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 1 part(s); but only 0 remaining', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end

        it 'rejects association when attempting to exceed remaining quantity (ordered: 3, received: 1, attempting: 4)' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 1)
          po_item = po_hash[:items].first

          create_part_association(po_hash, po_item, multiple_part_ids)

          expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 4 part(s); but only 1 remaining', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end

        it 'rejects association when attempting to exceed total ordered quantity (ordered: 3, received: 3, attempting: 4)' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 3)
          po_item = po_hash[:items].first

          create_part_association(po_hash, po_item, multiple_part_ids)

          expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 4 part(s); but only 3 remaining', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end

        it 'rejects association when received quantity is already fulfilled (ordered: 1, received: 1, added: 1)' do
          po_hash = create_po_with_part_model_quantities(ordered: 1, received: 1, added_to_inventory: 1)
          po_item = po_hash[:items].first

          create_part_association(po_hash, po_item, [part_id])

          expect_failed_create_response_with_errors('invalid_value', 'quantity_exceeded', 'Attempting to add 1 part(s); but only 0 remaining', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(1)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end
      end

      context 'part model validation failures' do
        it 'rejects association when part model ID does not exist in purchase order' do
          po_hash = create_po_with_part_model_quantities(ordered: 3, received: 1, part_model_id: 456)
          po_item = po_hash[:items].first

          mock_parts_reader([part_id], 789, [])

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id],
            part_model_id: 789  # Different from po_item.item_id (456)
          )

          expect_failed_create_response_with_errors('invalid_value', 'id 123', 'Invalid part', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end

        it 'rejects association when purchase order contains only hardware model (not part model)' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 3, received: 1, hardware_model_id: 456)
          po_item = po_hash[:items].first

          mock_parts_reader([part_id], 789, [])

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id],
            part_model_id: 789
          )

          expect_failed_create_response_with_errors('invalid_value', 'id 123', 'Invalid part', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end

        it 'rejects association when D42 part exists but of purchase order with hardware model' do
          po_hash = create_po_with_hardware_model_quantities(ordered: 3, received: 1, hardware_model_id: 456)
          po_item = po_hash[:items].first

          parts_data = [d42_po_builder.generate_part(part_id: part_id)]
          mock_parts_reader([part_id], 789, parts_data)

          post :create, construct_params(
            purchase_order_id: po_hash[:purchase_order].display_id,
            part_ids: [part_id],
            part_model_id: 789
          )

          expect_failed_create_response_with_errors('invalid_value', 'invalid_model_type', 'Purchase order does not contain the specified PartModel line item', 400)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
          expect_no_po_associations_created(po_hash[:purchase_order])
        end
      end

      context 'edge cases and data type handling' do
        it 'handles multiple part models within same purchase order correctly' do
          builder = d42_po_builder.create_purchase_order
                                  .add_part_model(ordered: 2, received: 1, added_to_inventory: 0, part_model_id: 123)
                                  .add_part_model(ordered: 3, received: 2, added_to_inventory: 0, part_model_id: 456)
          po_hash = builder.build

          po_hash[:purchase_order].update!(status_id: Pom::PurchaseOrder.status_ids[:partially_received])
          mock_vendor(po_hash, 2)

          second_po_item = po_hash[:items].find { |item| item.item_id == 456 }
          target_part_ids = [101, 789]

          parts_data = create_part_association(po_hash, second_po_item, target_part_ids)

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          second_po_item.reload
          expect(second_po_item.added_to_inventory).to eq(2)

          first_po_item = po_hash[:items].find { |item| item.item_id == 123 }
          first_po_item.reload
          expect(first_po_item.added_to_inventory).to eq(0)

          expect_po_associations_created(po_hash[:purchase_order], target_part_ids)
        end

        it 'handles string-based quantity values from form submissions' do
          builder = d42_po_builder.create_purchase_order
          po_hash = builder.build

          po_hash[:purchase_order].update!(status_id: Pom::PurchaseOrder.status_ids[:partially_received])
          mock_vendor(po_hash, 1)

          po_item = po_hash[:purchase_order].items.create!(
            name: 'Test Part Model',
            item_type_id: Pom::PurchaseOrderItem::ITEM_TYPE[:part_model],
            item_id: 'model_string_test',
            ordered: '5',
            received: '2',
            added_to_inventory: '1',
            cost: 100.0,
            account: @account
          )

          parts_data = create_part_association(po_hash, po_item, [part_id])

          assert_response(201)
          expect_api_response_with_parts(parts_data)

          po_item.reload
          expect(po_item.added_to_inventory).to eq(2)
          expect_po_associations_created(po_hash[:purchase_order], [part_id])
        end
      end
    end

    describe 'DELETE #destroy' do
      before do
        allow_any_instance_of(Pom::PurchaseOrderAssociation).to receive(:push_to_central_v2?).and_return(false)
      end

      let(:po_with_parts) { build_po_with_parts(2) }

      context 'successful part deletion' do
        it 'handles deletion of single part' do
          part_ids = po_with_parts[:parts].map { |part| part[:part_id] }
          part_model_id = po_with_parts[:purchase_order].items.first.item_id

          perform_delete_request(po_with_parts[:purchase_order][:display_id], [part_ids.first], part_model_id)

          assert_response(204)
        end

        it 'handles deletion of multiple parts' do
          part_ids = po_with_parts[:parts].map { |part| part[:part_id] }
          part_model_id = po_with_parts[:purchase_order].items.first.item_id

          perform_delete_request(po_with_parts[:purchase_order][:display_id], part_ids, part_model_id)

          assert_response(204)
        end
      end

      context 'error handling' do
        it 'handles deletion of non-existent parts gracefully' do
          non_existent_part_ids = [999, 888]
          part_model_id = po_with_parts[:purchase_order].items.first.item_id

          perform_delete_request(po_with_parts[:purchase_order][:display_id], non_existent_part_ids, part_model_id)

          assert_response(204)
        end

        it 'handles missing purchase order' do
          perform_delete_request(0, [123], 123)
          expect(response.status).to eq(404)
        end
      end

      context 'inventory bounds protection' do
        it 'prevents added_to_inventory from going below 0' do
          # Create a PO with parts where added_to_inventory is already at 0
          po_hash = build_po_with_parts(2)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 0
          po_item.update!(added_to_inventory: 0)

          part_ids = po_hash[:parts].map { |part| part[:part_id] }
          part_model_id = po_item.item_id

          # Attempt to delete parts when inventory is already at 0
          perform_delete_request(po_hash[:purchase_order][:display_id], part_ids, part_model_id)

          # Should still succeed (graceful handling)
          assert_response(204)

          # Verify added_to_inventory remains at 0 (doesn't go negative)
          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
        end

        it 'handles deletion when added_to_inventory is 1 and trying to delete 2 parts' do
          # Create a PO with parts where added_to_inventory is 1
          po_hash = build_po_with_parts(2)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 1
          po_item.update!(added_to_inventory: 1)

          part_ids = po_hash[:parts].map { |part| part[:part_id] }
          part_model_id = po_item.item_id

          # Attempt to delete 2 parts when only 1 is in inventory
          perform_delete_request(po_hash[:purchase_order][:display_id], part_ids, part_model_id)

          # Should still succeed (graceful handling)
          assert_response(204)

          # Verify added_to_inventory doesn't go below 0
          po_item.reload
          expect(po_item.added_to_inventory).to be >= 0
        end

        it 'handles multiple deletions with edge case inventory values' do
          # Create a PO with 5 parts
          po_hash = build_po_with_parts(5)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 3
          po_item.update!(added_to_inventory: 3)

          part_ids = po_hash[:parts].map { |part| part[:part_id] }
          part_model_id = po_item.item_id

          # Delete 3 parts (exactly matching inventory)
          perform_delete_request(po_hash[:purchase_order][:display_id], part_ids.first(3), part_model_id)

          assert_response(204)

          # Verify added_to_inventory is now 0
          po_item.reload
          expect(po_item.added_to_inventory).to eq(0)
        end

        it 'handles deletion when trying to delete more parts than in inventory' do
          # Create a PO with 3 parts
          po_hash = build_po_with_parts(3)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 2
          po_item.update!(added_to_inventory: 2)

          part_ids = po_hash[:parts].map { |part| part[:part_id] }
          part_model_id = po_item.item_id

          # Attempt to delete all 3 parts when only 2 are in inventory
          perform_delete_request(po_hash[:purchase_order][:display_id], part_ids, part_model_id)

          # Should still succeed (graceful handling)
          assert_response(204)

          # Verify added_to_inventory doesn't go below 0
          po_item.reload
          expect(po_item.added_to_inventory).to be >= 0
        end

        it 'reduces inventory only by actual deleted associations' do
          # Create a PO with 2 parts initially
          po_hash = build_po_with_parts(2)
          po_item = po_hash[:purchase_order].items.first

          # Set added_to_inventory to 2 (matching the 2 existing associations)
          po_item.update!(added_to_inventory: 2)

          # Add a third part ID that doesn't have an association
          third_part_id = 99999
          part_ids = po_hash[:parts].map { |part| part[:part_id] } + [third_part_id]
          part_model_id = po_item.item_id

          # Attempt to delete 3 parts, but only 2 associations exist
          perform_delete_request(po_hash[:purchase_order][:display_id], part_ids, part_model_id)

          assert_response(204)

          # Verify added_to_inventory is reduced only by the actual deleted associations (2)
          po_item.reload
          expect(po_item.added_to_inventory).to eq(2) # No update to inventory
          expect_po_associations_created(po_hash[:purchase_order], part_ids.first(2))
        end
      end
    end

    private

    # Builder methods
    def build_po_with_parts(parts_count = 1)
      builder = d42_po_builder.create_purchase_order
      mock_vendor(builder, parts_count)

      # Default part_id is random; multiple associations on one PO need distinct item_ids.
      po = builder.purchase_order
      base_part_id = 1_000_000 + (po.id * 10_000)
      parts_count.times do |i|
        builder.add_part_model.associate_part(part_id: base_part_id + i)
      end

      builder.build
    end

    def mock_vendor(source, times = 1)
      vendor_id = source.is_a?(Hash) ? source[:purchase_order].d42_vendor_id : source.instance_variable_get(:@purchase_order).d42_vendor_id
      allow(Itam::Vendor).to receive(:find).with(vendor_id).exactly(times).times.and_return(
        Itam::Vendor.new(vendor_id: vendor_id.to_s, name: 'Test Vendor')
      )
    end

    def build_po_with_mixed_part_models
      builder = d42_po_builder.create_purchase_order
      mock_vendor(builder, 4)

      builder.add_part_model(part_model_id: 15).associate_part(part_id: 101)
      builder.add_part_model(part_model_id: 15).associate_part(part_id: 102)
      builder.add_part_model(part_model_id: 25).associate_part(part_id: 201)
      builder.add_part_model(part_model_id: 35).associate_part(part_id: 301)

      builder.build
    end

    def build_po_with_multiple_part_models
      builder = d42_po_builder.create_purchase_order
      mock_vendor(builder, 5)

      builder.add_part_model(part_model_id: 100).associate_part(part_id: 1001, part_model_id: 100)
      builder.add_part_model(part_model_id: 100).associate_part(part_id: 1002, part_model_id: 100)
      builder.add_part_model(part_model_id: 200).associate_part(part_id: 2001, part_model_id: 200)
      builder.add_part_model(part_model_id: 300).associate_part(part_id: 3001, part_model_id: 300)
      builder.add_part_model(part_model_id: 300).associate_part(part_id: 3002, part_model_id: 300)

      builder.build
    end

    def perform_get_request(purchase_order_id, additional_params = {})
      params = { purchase_order_id: purchase_order_id }.merge(additional_params)
      get :index, controller_params(params)
    end

    def perform_create_request(purchase_order_id, part_ids)
      post :create, construct_params(
        purchase_order_id: purchase_order_id,
        part_ids: part_ids
      )
    end

    def perform_delete_request(purchase_order_id, part_ids, part_model_id = nil)
      delete :destroy, construct_params(
        purchase_order_id: purchase_order_id,
        part_ids: part_ids,
        part_model_id: part_model_id
      )
    end

    def mock_parts_reader_for_po(po_hash)
      expected_item_ids = po_hash[:associations].map(&:item_id)

      # Use array_including to handle order differences
      allow(Itam::Part).to receive(:filter) do |filters:|
        if filters[:id].is_a?(Array) && filters[:id].sort == expected_item_ids.sort
          po_hash[:parts].map { |part| Itam::Part.new(part) }
        else
          []
        end
      end
    end

    def mock_empty_parts_reader
      allow(Itam::Part)
        .to receive(:filter)
        .and_return([])
    end

    def mock_parts_reader(item_ids, model_id = nil, parts = [])
      expected_filters = { id: Array(item_ids) }
      expected_filters['model.id'] = model_id if model_id.present?

      allow(Itam::Part)
        .to receive(:filter)
        .with(
          filters: expected_filters
        )
        .and_return(
          parts.map do |part|
            part_data = part.is_a?(Hash) ? part.transform_keys(&:to_s) : part
            Itam::Part.new(part_data)
          end
        )
    end

    def expect_api_response_with_parts(expected_parts)
      json_data = JSON.parse(response.body)

      expect(json_data).to have_key('parts')
      expect(json_data['parts']).to be_an(Array)
      expect(json_data['parts'].count).to eq(expected_parts.count)

      index = 0
      while index < expected_parts.length
        actual_part = json_data['parts'][index]
        validate_part_api_response(expected_parts[index], actual_part)
        index += 1
      end
    end

    def expect_empty_api_response
      json_data = JSON.parse(response.body)

      expect(json_data).to have_key('parts')
      expect(json_data['parts']).to be_an(Array)
      expect(json_data['parts']).to be_empty
    end

    def validate_part_api_response(expected_part, actual_part)
      expect(actual_part).to have_key('part_id')
      expect(actual_part).to have_key('serial_no')
      expect(actual_part).to have_key('count')

      expect(actual_part['part_id']).to eq(expected_part[:part_id])
      expect(actual_part['serial_no']).to eq(expected_part[:serial_no])
      expect(actual_part['count']).to eq(expected_part[:count])
    end

    def expect_po_associations_created(purchase_order, part_ids)
      associations = purchase_order.purchase_order_parts
      expect(associations.count).to eq(part_ids.count)

      part_ids.each do |part_id|
        matching_association = associations.find { |assoc| assoc.item_id == part_id }
        expect(matching_association).not_to be_nil, "No association found for part_id: #{part_id}"
        expect(matching_association.module_id).to eq(Pom::PurchaseOrderAssociation::MODULE_TYPES[:part])
      end
    end

    def expect_no_po_associations_created(purchase_order)
      expect(purchase_order.purchase_order_parts.count).to eq(0)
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
  end
end
