# frozen_string_literal: true

module DocumentGenerator
  module Services
    class FieldValueCleanupService < ApplicationService
      BATCH_SIZE = 200

      attr_reader :template_form_id, :column_names, :created_before, :cleanup_type, :choice_id, :user_id

      # @param template_form_id [Integer] ID of the DocumentTemplateForm (required for :field_deletion)
      # @param column_names [Array<String>] Column names to clean up (required for :field_deletion)
      # @param created_before [Time] Only clean up records created before this timestamp
      # @param cleanup_type [Symbol] Type of cleanup: :field_deletion, :choice_deletion, :user_lookup_deletion
      # @param choice_id [Integer] Choice ID to nullify (required for :choice_deletion)
      # @param user_id [Integer] User ID to nullify (required for :user_lookup_deletion)
      def initialize(template_form_id: nil, column_names: [], created_before: nil, cleanup_type: :field_deletion, choice_id: nil, user_id: nil)
        @template_form_id = template_form_id
        @column_names = Array(column_names).map(&:to_s)
        @created_before = created_before
        @cleanup_type = cleanup_type.to_sym
        @choice_id = choice_id
        @user_id = user_id
      end

      def call
        cleaned_count = case cleanup_type
        when :field_deletion
          cleanup_field_deletion
        when :choice_deletion
          cleanup_choice_deletion
        when :user_lookup_deletion
          cleanup_user_lookup_deletion
        else
          return Result.failure("Unknown cleanup_type: #{cleanup_type}")
        end

        Result.success(cleaned_count: cleaned_count)
      rescue StandardError => e
        Result::ErrorHandler.call(e, context: 'FieldValueCleanupService')
      end

      private

      def cleanup_field_deletion
        return 0 if column_names.blank?

        columns_by_blob = group_columns_by_blob
        cleanup_values(columns_by_blob)
      end

      def cleanup_choice_deletion
        return 0 if choice_id.blank?

        cleanup_blob_values(
          blob_column: :cf_dropdown,
          target_id: choice_id,
          documents_scope: get_documents_scope_for_template_forms
        )
      end

      def cleanup_user_lookup_deletion
        return 0 if user_id.blank?

        cleanup_blob_values(
          blob_column: :cf_lookup,
          target_id: user_id,
          documents_scope: get_account_wide_documents_scope
        )
      end

      def cleanup_blob_values(blob_column:, target_id:, documents_scope:)
        user_lookup_field = target_id == user_id
        cleaned_count = 0
        target_id_str = target_id.to_s
        user_lookup_columns_cache = {} if user_lookup_field

        documents_scope.find_each(batch_size: BATCH_SIZE) do |document|
          record = document.flexifield_0
          next if record.blank?

          blob_data = record.send(blob_column)
          next if blob_data.blank?

          restricted_keys = user_lookup_column_names(document.template_id, user_lookup_columns_cache) if user_lookup_field
          next unless nullify_matching_values(blob_data, target_id_str, restricted_keys: restricted_keys)

          record.send("#{blob_column}=", blob_data)
          record.save!
          document.sync_with_central
          cleaned_count += 1
        end

        cleaned_count
      end

      def nullify_matching_values(blob_data, target_id_str, restricted_keys: nil)
        updated = false
        blob_data.each do |field_key, value|
          next if restricted_keys && !restricted_keys.include?(field_key)
          if value.to_s == target_id_str
            blob_data[field_key] = nil
            updated = true
          end
        end
        updated
      end

      def user_lookup_column_names(template_id, cache)
        cache[template_id] ||= begin
          form = DocumentTemplateForm.find_by(template_id: template_id)
          if form.blank?
            []
          else
            form.fields.filter_map do |field|
              field.column_name if field.lookup_field? &&
                LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(field.field_options&.dig('data_source').to_i)
            end
          end
        end
      end

      def get_account_wide_documents_scope
        Catalog::RequestedDocument
          .where(account_id: Account.current.id)
          .includes(:flexifield_0) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
      end

      # Groups column_names by their blob column
      # e.g., { 'cf_str' => ['cf_str_01', 'cf_str_02'], 'cf_dropdown' => ['cf_dropdown_01'] }
      def group_columns_by_blob
        column_names.each_with_object({}) do |column_name, hash|
          blob_column = extract_blob_column(column_name)
          next if blob_column.nil?

          hash[blob_column] ||= []
          hash[blob_column] << column_name
        end
      end

      # Extracts blob column name from field column name
      # e.g., 'cf_str01' -> 'cf_str', 'cf_str_01' -> 'cf_str', 'cf_dropdown02' -> 'cf_dropdown'
      def extract_blob_column(column_name)
        # Handle both formats: cf_str01 and cf_str_01
        match = column_name.match(/^(cf_\w+?)_?\d+$/)
        match&.[](1)
      end

      def cleanup_values(columns_by_blob)
        cleaned_count = 0
        documents_scope = get_documents_scope_for_template_forms

        documents_scope.find_each(batch_size: BATCH_SIZE) do |document|
          record = document.flexifield_0
          next if record.blank?

          next unless update_record_blob_columns(record, columns_by_blob)

          record.save!
          document.sync_with_central
          cleaned_count += 1
        end

        cleaned_count
      end

      def update_record_blob_columns(record, columns_by_blob)
        record_updated = false

        columns_by_blob.each do |blob_column, keys_to_remove|
          blob_data = record.send(blob_column)
          next if blob_data.blank?

          column_updated = false
          keys_to_remove.each do |key|
            if blob_data.key?(key)
              blob_data.delete(key)
              column_updated = true
            end
          end

          if column_updated
            record.send("#{blob_column}=", blob_data)
            record_updated = true
          end
        end

        record_updated
      end

      def get_documents_scope_for_template_forms
        template_id = DocumentTemplateForm.find(template_form_id).template_id
        documents_scope = Catalog::RequestedDocument.where(template_id: template_id).includes(:flexifield_0) # rubocop:disable Cop/CopDisableFinder, Naming/VariableNumber
        documents_scope = documents_scope.where('created_at < ?', created_before) if created_before.present?
        documents_scope
      end
    end
  end
end
