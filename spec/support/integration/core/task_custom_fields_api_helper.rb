# frozen_string_literal: true

module Integration
  module Core
    # Shared helpers for task custom field integration specs.
    #
    # Provides custom field definition builders, value constructors,
    # field management via the private task_fields API, and module-agnostic
    # dispatch wrappers for task CRUD operations.
    #
    # Include alongside `Itil::ItTaskFieldHelper` and one of the core
    # entity helpers (TicketApiHelper, ChangesApiHelper, etc.).
    module TaskCustomFieldsApiHelper
      CHECKBOX_FIELD_TYPE = 1006

      EXPECTED_CUSTOM_FIELD_TYPES = %w[
        custom_checkbox custom_date custom_decimal custom_dropdown
        custom_number custom_paragraph custom_text custom_url
      ].freeze

      # ════════════════════════════════════════════════════════════════════
      # CUSTOM FIELD DEFINITIONS
      # ════════════════════════════════════════════════════════════════════

      # Build an array of 8 custom field definitions covering every
      # supported task field kind.
      #
      # @param suffix [String] unique suffix for label uniqueness
      # @return [Array<Hash>] field definition hashes ready for the PUT payload
      def build_custom_field_definitions(suffix)
        base = {
          custom: true, visible: true, placeholder: '', required: false,
          required_for_closure: false, choices: [], action: 'create', fields: [],
          field_options: {
            visible_in_portal: 'true', required_for_create: 'false',
            required_for_closure: 'false', pdf: 'true',
            visible_in_public: false, bot_question: ''
          }
        }
        [
          base.deep_dup.merge(label: "text_#{suffix}", type: 1001, position: 12,
                              column_type_blob: true),
          base.deep_dup.merge(label: "para_#{suffix}", type: 1008, position: 13,
                              column_type_blob: true),
          base.deep_dup.merge(label: "checkbox_#{suffix}", type: CHECKBOX_FIELD_TYPE,
                              position: 14),
          base.deep_dup.merge(label: "number_#{suffix}", type: 1021, position: 15),
          base.deep_dup.merge(label: "dropdown_#{suffix}", type: 1003, position: 16,
                              choices: [{ value: 'First Choice', id: '1',
                                          dependent_ids: {}, position: 1 }]),
          base.deep_dup.merge(label: "date_#{suffix}", type: 1018, position: 17).tap do |f|
            f[:field_options] = f[:field_options].merge(date_only: 'true')
          end,
          base.deep_dup.merge(label: "decimal_#{suffix}", type: 1010, position: 18),
          base.deep_dup.merge(label: "url_#{suffix}", type: 1009, position: 19,
                              column_type_blob: true)
        ]
      end

      # ════════════════════════════════════════════════════════════════════
      # FIELD MANAGEMENT (Private API)
      # ════════════════════════════════════════════════════════════════════

      # GET the current field definitions from the private API, returning
      # parsed JSON (string keys guaranteed).
      #
      # @param mod [Symbol] ITIL module (:ticket, :change, :problem, :release)
      # @param headers [Hash] HTTP headers (should omit Content-Type for GET)
      # @return [Array<Hash>] field hashes with string keys
      def fetch_task_fields_from_api(mod, headers:)
        get task_field_update_path(mod), params: { page: 1, per_page: 100 }, headers: headers
        @account.make_current
        JSON.parse(response.body)[task_field_root_key(mod)]
      end

      # PUT a complete fields array to the private task_fields endpoint.
      #
      # @param mod [Symbol] ITIL module (:ticket, :change, :problem, :release)
      # @param fields_array [Array<Hash>] full field payload (defaults + custom)
      # @param headers [Hash] HTTP headers (must include authentication)
      def put_task_custom_fields(mod, fields_array, headers:)
        put task_field_update_path(mod),
            params: { task_field_param_key(mod) => fields_array.to_json },
            headers: headers, as: :json
        @account.make_current
      end

      # Reset the task form, then append custom field definitions and PUT.
      #
      # @param mod [Symbol] ITIL module
      # @param cf_defs [Array<Hash>] custom field definitions from {#build_custom_field_definitions}
      # @param headers [Hash] HTTP headers
      def setup_task_custom_fields!(mod, cf_defs, headers:)
        reset_task_form(mod)
        payload = task_fields_json(mod).map(&:deep_dup) + cf_defs
        put_task_custom_fields(mod, payload, headers: headers)
      end

      # Fetch the v2 task fields index and extract the dropdown choice ID.
      #
      # @param mod [Symbol] ITIL module
      # @param dropdown_label [String] label of the dropdown custom field
      # @param headers [Hash] HTTP headers (should omit Content-Type for GET)
      # @return [Integer] first choice ID for the dropdown field
      def fetch_dropdown_choice_id(mod, dropdown_label, headers:)
        get "/api/v2/#{mod}_task_fields", headers: headers
        @account.make_current
        json = JSON.parse(response.body)
        dd_field = json[task_field_root_key(mod)]
                     .detect { |f| f['label']&.include?(dropdown_label) }
        dd_field['choices'][0]['id'].to_i
      end

      # ════════════════════════════════════════════════════════════════════
      # CUSTOM FIELD VALUE BUILDERS
      # ════════════════════════════════════════════════════════════════════

      # Build a hash with valid values for all 8 custom field types.
      #
      # @param defs [Array<Hash>] custom field definitions
      # @param dd_choice_id [Integer] dropdown choice ID
      # @return [Hash] label => value pairs
      def all_custom_field_values(defs, dd_choice_id)
        {
          defs[0][:label] => 'Sample text',
          defs[1][:label] => 'paragraph',
          defs[2][:label] => true,
          defs[3][:label] => 23,
          defs[4][:label] => dd_choice_id,
          defs[5][:label] => "#{(Time.zone.today + 1).iso8601}T00:00:00Z",
          defs[6][:label] => '23.2',
          defs[7][:label] => 'https://example.com'
        }
      end

      # Build a hash with values for a subset of custom fields (text, url, paragraph).
      #
      # @param defs [Array<Hash>] custom field definitions
      # @return [Hash] label => value pairs
      def partial_custom_field_values(defs)
        {
          defs[0][:label] => 'Sample text',
          defs[7][:label] => 'https://example.com',
          defs[1][:label] => 'paragraph'
        }
      end

      # Expected defaults for custom fields not explicitly set on a task.
      #
      # @param defs [Array<Hash>] custom field definitions
      # @return [Hash] label => nil/false pairs
      def expected_partial_defaults(defs)
        {
          defs[6][:label] => nil,
          defs[3][:label] => nil,
          defs[4][:label] => nil,
          defs[5][:label] => nil,
          defs[2][:label] => false
        }
      end

      # Build invalid custom field values that trigger type-mismatch errors.
      #
      # @param defs [Array<Hash>] custom field definitions
      # @return [Hash] label => invalid-value pairs (7 fields, excludes url)
      def invalid_custom_field_values(defs)
        {
          defs[0][:label] => rand(1000..9999),
          defs[1][:label] => rand(1000..9999),
          defs[2][:label] => 'not_boolean',
          defs[3][:label] => 'not_a_number',
          defs[4][:label] => 'invalid_choice',
          defs[5][:label] => 'true',
          defs[6][:label] => 'not_a_decimal'
        }
      end

      # ════════════════════════════════════════════════════════════════════
      # TASK BODY
      # ════════════════════════════════════════════════════════════════════

      # Build a minimal task creation payload with dynamic data.
      #
      # @param overrides [Hash] keys to override
      # @return [Hash] task attributes
      def task_body(overrides = {})
        {
          title: "Task #{SecureRandom.hex(4)}",
          description: 'Task for custom field testing',
          due_date: 1.day.from_now.iso8601,
          status: 1,
          notify_before: 0
        }.merge(overrides)
      end

      # ════════════════════════════════════════════════════════════════════
      # ASSERTION HELPERS
      # ════════════════════════════════════════════════════════════════════

      # Assert that every key in +expected_cf+ matches the corresponding
      # value in +actual_cf+.
      #
      # @param actual_cf [Hash] custom_fields hash from the API response
      # @param expected_cf [Hash] expected label => value pairs
      def verify_custom_fields_match(actual_cf, expected_cf)
        expected_cf.each do |key, expected_val|
          expect(actual_cf[key]).to eq(expected_val),
            "Custom field '#{key}': expected #{expected_val.inspect}, got #{actual_cf[key].inspect}"
        end
      end
    end
  end
end
