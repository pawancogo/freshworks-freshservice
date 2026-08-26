# frozen_string_literal: true

module Formserv
  module FieldOptionsHelper
    extend ActiveSupport::Concern

    # Single entry point for "field options for API": expr conversion, expression_details, and attachment whitelist.
    # Use everywhere (blueprint, as_json, ember_json, process_nested_fields) for consistent API contract.
    #
    # @param options [Hash] Options hash. Supports :strip (default true) and :include_expression_details (default true).
    # @return [Hash] field_options hash with expr in liquid format, optional expression_details, and allowed_file_types for attachments.
    def field_options_for_api(options = {})
      strip = options.fetch(:strip, true)
      include_expression_details = options.fetch(:include_expression_details, true)

      opts = field_options.dup

      if formula_field?
        opts['expr'] = opts['expr'].gsub(::FormService::Formula::FieldConstants::EVALSERV_FORMAT_REGEX, '{{\1}}') if opts['expr']&.include?('#{')
        if include_expression_details
          expression_details = compute_expression_details_for_api(strip: strip)
          opts['expression_details'] = expression_details if expression_details
        end
      end

      opts = enrich_field_options_for_portal_api(opts) if attachment_field?

      opts
    end

    # Applies field_options_for_api to a JSON tree (hash). Always invoked on the model (self); json is the
    # serialized hash for this field. For nested nodes we resolve the model per json['fields'] entry and call
    # this method on that model with its hash — we never call model methods on raw JSON.
    #
    # @param json [Hash] Serialized field hash with 'field_options' and optionally 'fields' (nested).
    # @param options [Hash] Options hash (e.g. from as_json).
    def apply_field_options_for_api_to_json(json, options = {})
      key = field_options_key_for_json(json)
      if formula_field? || attachment_field?
        strip = resolve_strip_for_api(options)
        include_expression_details = resolve_include_expression_details_for_api(options)
        json[key] = field_options_for_api(strip: strip, include_expression_details: include_expression_details)
      end
      apply_field_options_to_nested_fields(json, options)
    end

    # True when as_json is building for an API/portal response (so we apply field_options_for_api / liquid).
    # When false (e.g. admin edit form @custom_fields.to_json with no options), we keep evalserv.
    def building_field_options_for_api?(options)
      options[:include_formula_metadata] || options[:ember] || options[:translate] || options[:support_portal_mode]
    end

    private

    def resolve_strip_for_api(options)
      options.key?(:strip) ? options[:strip] : !options[:support_portal_mode]
    end

    def resolve_include_expression_details_for_api(options)
      options.key?(:include_expression_details) ? options[:include_expression_details] : !!options[:include_formula_metadata]
    end

    def field_options_key_for_json(json)
      json.key?('field_options') ? 'field_options' : :field_options
    end

    def apply_field_options_to_nested_fields(json, options)
      return if json['fields'].blank?

      selected_fields = json['fields'].first.dig('field_options', 'dependent') ? _parent_form.flat_dependent_fields : fields
      json['fields'].each do |nested_field|
        field = selected_fields&.detect { |f| f.id.eql?(nested_field['id']) }
        field.apply_field_options_for_api_to_json(nested_field, options) if field
      end
    end
  end
end
