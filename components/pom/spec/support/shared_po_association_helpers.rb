# frozen_string_literal: true

# Shared helper methods for PurchaseOrder association controller specs
# Contains only the genuinely common methods used by both Parts and Devices controllers
module Components
  module Pom
    module Spec
      module Support
        module SharedPoAssociationHelpers
          # Common error validation methods - these are identical in both specs
          def validate_error_structure(json_data)
            expect(json_data).to have_key('message')
            expect(json_data['message']).to be_a(::Hash)
          end

          def validate_error_code(json_data, error_code)
            expect(json_data['message']).to have_key('error_code')
            expect(json_data['message']['error_code']).to eq(error_code)
          end

          def validate_error_message(json_data, error_message_fragment)
            expect(json_data['message']).to have_key('error_msg')
            expect(json_data['message']['error_msg']).to include(error_message_fragment)
          end

          def validate_errors_structure(json_data)
            expect(json_data).to have_key('description')
            expect(json_data).to have_key('errors')
            expect(json_data['errors']).to be_an(::Array)
            expect(json_data['errors']).not_to be_empty
          end

          def validate_first_error(first_error, error_code, field_value, error_message_fragment)
            validate_first_error_code(first_error, error_code)
            validate_first_error_field(first_error, field_value) if field_value
            validate_first_error_message(first_error, error_message_fragment) if error_message_fragment
          end

          def validate_first_error_code(first_error, error_code)
            expect(first_error).to have_key('code')
            expect(first_error['code']).to eq(error_code)
          end

          def validate_first_error_field(first_error, field_value)
            expect(first_error).to have_key('field')
            expect(first_error['field']).to include(field_value.to_s)
          end

          def validate_first_error_message(first_error, error_message_fragment)
            expect(first_error).to have_key('message')
            expect(first_error['message']).to include(error_message_fragment)
          end

          # Common response expectation methods - these are identical in both specs
          def expect_failed_create_response(error_code, error_message_fragment = nil, status = 400)
            expect(response.status).to eq(status)

            json_data = ::JSON.parse(response.body)
            validate_error_structure(json_data)
            validate_error_code(json_data, error_code)
            validate_error_message(json_data, error_message_fragment) if error_message_fragment
          end

          def expect_failed_create_response_with_errors(error_code, field_value = nil, error_message_fragment = nil, status = 400)
            expect(response.status).to eq(status)

            json_data = ::JSON.parse(response.body)
            validate_errors_structure(json_data)

            first_error = json_data['errors'].first
            validate_first_error(first_error, error_code, field_value, error_message_fragment)
          end

          def expect_failed_index_response_with_errors(error_code, field_value = nil, error_message_fragment = nil, status = 400)
            expect(response.status).to eq(status)

            json_data = ::JSON.parse(response.body)
            validate_errors_structure(json_data)

            first_error = json_data['errors'].first
            validate_first_error(first_error, error_code, field_value, error_message_fragment)
          end

          # Common request helper methods
          # Note: construct_params is handled by TestCaseMethods in spec/support/test_case_methods.rb
          # No need to override it here

          # Common builder helper
          def d42_po_builder
            ::PurchaseOrderTestHelper::D42PurchaseOrderBuilder.new(@account)
          end

          # Common quantity-based status determination logic
          def determine_po_status(ordered, received)
            (ordered == received) ? :received : :partially_received
          end

          # Common empty API response expectation
          def expect_empty_api_response
            json_data = ::JSON.parse(response.body)
            # Both controllers have similar structure but different keys
            # This will be overridden in each spec if needed
            expect(json_data).to be_a(::Hash)
          end
        end
      end
    end
  end
end
