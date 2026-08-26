# frozen_string_literal: true
module Formserv
  module Attachment
    module FieldMethods
      extend ActiveSupport::Concern

      DEFAULT_ATTACHMENT_FIELD_LIMIT = 10
      DEFAULT_ATTACHMENT_COL_PREFIX = 'attachment_'.freeze

      included do
        before_save :attachment_field_limit, if: -> { new_attachment_field? }
      end

      def attachment_fields_slots
        (1..attachment_field_limit_value).collect { |n| "#{attachment_col_prefix_value}#{'%02d' % n}" }
      end

      def compute_attachment_column
        used_col_list = @parent_form.attachment_fields.map(&:column_name)
        (attachment_fields_slots - used_col_list).first
      end

      def attachment_field_limit
        attachment_count = @parent_form.flat_fields.filter_map { |f| f.name if f.attachment_field? && !f.deleted }.uniq.size
        errors.add(label.to_sym, :invalid, message:'Max custom fields reached') if attachment_count >= attachment_field_limit_value
      end

      def attachment_field?
        type == self.class::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_attachment]
      end

      def new_attachment_field?
        attachment_field? && (id.blank? || (new_attachment_field_exist? && root_field && root_field.field_options['section_info'].present?))
      end

      def deserialize_file_types
        file_types = field_options['allowed_file_types']
        file_types = case file_types
        when String
          JSON.parse(file_types)
        when Array
          file_types
        else
          []
        end
        file_types.map(&:strip).map(&:downcase).uniq
      end

      # Enrich field_options hash for portal API (e.g. add allowed_file_types from account when empty).
      # Called from Formserv::FieldOptionsHelper#field_options_for_api when building API/support payloads.
      def enrich_field_options_for_portal_api(field_opts)
        field_opts['allowed_file_types'] = allowed_file_types_for_portal_api if attachment_field?
        field_opts
      end

      # For portal APIs only: when allowed_file_types is empty, use account whitelist; otherwise use stored value.
      # Returns a JSON string in the same format as stored (e.g. "[".pdf", ".doc"]") so API contract is unchanged.
      # Must always return a string (not an array) so frontend JSON.parse(allowed_file_types) does not throw.
      def allowed_file_types_for_portal_api
        raw = field_options['allowed_file_types']
        parsed = parse_allowed_file_types_value(raw)
        (parsed.presence || Account.current.whitelisted_attachment_extensions).to_json
      end

      private

      def parse_allowed_file_types_value(value)
        return [] if value.nil? || value == '[]'
        value.is_a?(String) ? JSON.parse(value) : value
      rescue JSON::ParserError
        []
      end

      def attachment_field_limit_value
        if self.class.const_defined?(:ATTACHMENT_FIELD_LIMIT)
          self.class::ATTACHMENT_FIELD_LIMIT
        else
          DEFAULT_ATTACHMENT_FIELD_LIMIT
        end
      end

      def attachment_col_prefix_value
        if self.class.const_defined?(:ATTACHMENT_COL_PREFIX)
          self.class::ATTACHMENT_COL_PREFIX
        else
          DEFAULT_ATTACHMENT_COL_PREFIX
        end
      end

      def new_attachment_field_exist?
        !find_existing_attachment_fields[column_name]
      end

      def find_existing_attachment_fields
        @parent_form.existing_attachment_fields
      end
    end
  end
end
