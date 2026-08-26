# frozen_string_literal: true
module FormService
  module Attachment
    module ValidationHelper
      include ActionView::Helpers::NumberHelper

      private

      def initialize_attachments(attachments)
        @default_attachments = attachments || []
        @custom_field_attachments = {}
      end

      # sanitized_name is used as key for controller lookup (e.g., "attachment_sr_123456")
      # field.name is used for error messages (e.g., "cf_attachment_sr")
      def validate_field_attachment_limit(field, validation_hash, sanitized_name = nil)
        validation_hash[:custom_length] = { maximum: field.field_options[:max_attachment_limit].to_i, element_type: 'Attachments' }

        # Use sanitized_name as key if provided, otherwise fall back to field.name
        key = sanitized_name || field.name
        param_value = sanitized_name ? @params[sanitized_name] : @params[field.name]

        @custom_field_attachments[key] = {
          field_name: field.name,
          allowed_file_types: fetch_allowed_file_types(field),
          value: param_value,
          label: field.label || field.name,
          max_count: validation_hash[:custom_length][:maximum],
          is_uploaded_file: uploaded_files?(param_value)
        }
      end

      def uploaded_files?(values)
        return false if values.blank?
        Array(values).first.respond_to?(:original_filename)
      end

      def fetch_allowed_file_types(field)
        allowed = field.field_options[:allowed_file_types]
        return [] if allowed.nil? || allowed == '[]'
        allowed.is_a?(String) ? JSON.parse(allowed) : allowed
      rescue JSON::ParserError
        []
      end

      # Only adds errors for the three attachment-field cases: size, count, and file type.
      # Does not add or modify any other validation errors (e.g. required, inclusion).
      def field_attachments
        return if Account.current.itsm_sr_new_fields? && custom_field_attachments.blank?
        validate_field_attachments_size
        return if errors.details[:custom_field_attachments].present?
        count_violations = validate_attachment_field_counts
        extension_violations = validate_field_attachment_extensions
        add_attachment_count_and_extension_errors(count_violations, extension_violations)
      end

      def validate_field_attachments_size
        default_attachments_size = default_attachments.present? ? compute_default_attachments_size(:attachments) : 0
        custom_attachments_size = compute_custom_attachments_size(:attachments)
        errors.add(:custom_field_attachments, :invalid) and return if custom_attachments_size.nil?
        max_size = AccountConstants.max_attachment_size_bytes
        errors.add(:attachments, :invalid_size, current_size: number_to_human_size(default_attachments_size + custom_attachments_size), max_size: number_to_human_size(max_size)) if (default_attachments_size + custom_attachments_size) > max_size
      end

      def compute_default_attachments_size(attachments_model)
        Account.current.send(attachments_model).where(id: default_attachments).sum(&:content_file_size)
      end

      def compute_custom_attachments_size(attachments_model)
        return 0 if @custom_field_attachments.blank?
        uploaded_values = []
        db_values = []

        @custom_field_attachments.each_value do |attachment_hash|
          values = Array(attachment_hash[:value]).compact
          next if values.empty?

          attachment_hash[:is_uploaded_file] ? uploaded_values.concat(values) : db_values.concat(values)
        end

        total_size = 0
        if uploaded_values.present?
          size = compute_uploaded_files_size(uploaded_values)
          total_size += size
        end

        if db_values.present?
          size = compute_attachments_size_from_db(attachments_model, db_values)
          return if size.nil?
          total_size += size
        end

        total_size
      end

      def compute_uploaded_files_size(uploaded_files)
        return 0 if uploaded_files.blank?
        uploaded_files.sum { |file| file.respond_to?(:size) ? file.size : 0 }
      end

      def compute_attachments_size_from_db(attachments_model, attachment_ids)
        return 0 if attachment_ids.blank?
        attachment_ids = attachment_ids.compact.uniq
        return 0 if attachment_ids.blank?

        attachments = Account.current.send(attachments_model).find(attachment_ids)
        @custom_attachments_cache = attachments.index_by(&:id)
        attachments.sum(&:content_file_size)
      rescue StandardError
        nil
      end

      # Returns a list of count violations: [{ field_label:, params: {} }, ...]. Does not add errors.
      def validate_attachment_field_counts
        violations = []
        @custom_field_attachments.each do |_field_name, attachment_hash|
          raw = attachment_hash[:value]
          values = raw.is_a?(String) ? raw.to_s.split(',').map(&:strip).reject(&:blank?) : Array(raw).compact
          max_count = attachment_hash[:max_count].to_i
          next if max_count.zero? || values.length <= max_count
          label = attachment_hash[:label] || _field_name
          file_or_files = (max_count == 1) ? 'file' : 'files'
          violations << {
            field_label: label,
            params: {
              field_label: label,
              current_count: values.length,
              max_count: max_count,
              element_type: 'Attachments',
              file_or_files: file_or_files
            }
          }
        end
        violations
      end

      # Returns a list of extension violations: [{ field_label:, params: {} }, ...]. Does not add errors.
      def validate_field_attachment_extensions
        invalid_extensions_by_field = collect_invalid_extensions_by_field
        invalid_extensions_by_field.filter_map do |field_label, exts|
          next if exts.blank?

          extensions_list = format_unsupported_extensions_list(exts)
          { field_label: field_label, params: { field_label: field_label, extensions_list: extensions_list } }
        end
      end

      def collect_invalid_extensions_by_field
        @custom_field_attachments.each_with_object({}) do |(field_name, attachment_hash), result|
          exts = invalid_extensions_for_field(attachment_hash, field_name)
          next if exts.empty?

          label = attachment_hash[:label] || field_name
          result[label] = ((result[label] || []) + exts).uniq
        end
      end

      def invalid_extensions_for_field(attachment_hash, _field_name)
        return [] if attachment_hash[:value].blank? || attachment_hash[:allowed_file_types].blank?

        attachments = resolve_attachments_for_extension_check(attachment_hash)
        allowed = attachment_hash[:allowed_file_types]
        is_uploaded = attachment_hash[:is_uploaded_file]
        collect_invalid_extensions(attachments, allowed, is_uploaded)
      end

      def resolve_attachments_for_extension_check(attachment_hash)
        values = attachment_hash[:value]
        if attachment_hash[:is_uploaded_file]
          Array(values)
        else
          Array(values).filter_map { |id| @custom_attachments_cache&.[](id.to_i) }
        end
      end

      def collect_invalid_extensions(attachments, allowed, is_uploaded_file)
        attachments.each_with_object([]) do |file, list|
          ext = file_extension_for_validation(file, is_uploaded_file)
          next if ext.blank? || allowed.include?(ext)

          list << ext unless list.include?(ext)
        end
      end

      def file_extension_for_validation(file, is_uploaded_file)
        filename = is_uploaded_file ? file.original_filename : file.content.original_filename
        File.extname(filename.to_s).downcase
      end

      # Adds one error per field: combined when both count and extension violated, else single error.
      def add_attachment_count_and_extension_errors(count_violations, extension_violations)
        count_by_label = count_violations.index_by { |v| v[:field_label] }
        ext_by_label = extension_violations.index_by { |v| v[:field_label] }
        all_labels = (count_by_label.keys | ext_by_label.keys).uniq

        all_labels.each do |field_label|
          count_violation = count_by_label[field_label]
          ext_violation = ext_by_label[field_label]

          if count_violation && ext_violation
            combined_params = count_violation[:params].merge(ext_violation[:params])
            errors.add(:custom_field_attachments, :attachment_count_and_unsupported_types, **combined_params)
          elsif count_violation
            errors.add(:custom_field_attachments, :attachment_count_exceeded, **count_violation[:params])
          elsif ext_violation
            errors.add(:custom_field_attachments, :invalid_extension, **ext_violation[:params])
          end
        end
      end

      # Formats a list of extensions for the "unsupported file types" message.
      # ".jpg" -> "JPG"; [".jpg", ".png"] -> "JPG and PNG"; [".jpg", ".png", ".gif"] -> "JPG, PNG, and GIF"
      def format_unsupported_extensions_list(extensions)
        display = extensions.uniq.map { |ext| ext.to_s.sub(/\A\./, '').upcase.presence || ext.to_s }
        display.to_sentence
      end
    end
  end
end
