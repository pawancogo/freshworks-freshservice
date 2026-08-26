# frozen_string_literal: true

module Catalog
  class RequestedDocument
    module CentralV2Methods
      extend ActiveSupport::Concern

      # Methods used for central payload serialization (blueprint fields)
      def status_hash
        {
          id: self.class.statuses[status],
          value: status
        }
      end

      def esign_app
        return if esign_app_id.blank?

        {
          id: esign_app_id,
          name: esign_provider_name || DocTemplate::Constants::NATIVE_APP
        }
      end

      def storage_meta_hash
        {
          storage_app_name: storage_app_name,
          storage_file_path: storage_file_path,
          storage_status: storage_status,
          storage_dynamic_folder_path: storage_dynamic_folder_path
        }
      end

      def custom_fields_hash
        custom_form.fields.map do |field|
          mapped = {
            id: field.id,
            name: field.name,
            label: field.label,
            column: field.column_name,
            type: field.type_as_token,
            value: custom_field_value(field)
          }
          mapped[:data_source] = field.field_options[:data_source] if field.lookup_field?
          mapped
        end
      end

      def custom_field_value(field)
        return dropdown_field_value(field) if field.type_as_token == 'dropdown'
        return lookup_field_values[field.name] if field.lookup_field?

        custom_field[field.name]
      end

      # Central publishing hooks
      def collect_model_changes
        super()
        return if @central_changes.blank?

        transform_template_id_changes if @central_changes.key?(:template_id)
        transform_version_id_changes if @central_changes.key?(:version_id)
        append_status_id_changes if @central_changes.key?(:status)
        append_storage_app_name_changes if @central_changes.key?(:storage_app_id)
        append_custom_field_changes
      end

      private

      def dropdown_field_value(field)
        choice_id = custom_field[field.name]
        return if choice_id.blank?

        choice = field.choices.find { |c| c.id == choice_id }
        return if choice.blank?

        { id: choice.id, value: choice.value }
      end

      def lookup_field_values
        @lookup_field_values ||= begin
          custom_field_hash = custom_form.lookup_fields
                                         .group_by { |f| f.field_options[:data_source] }
                                         .reject { |k, _| k.nil? }
                                         .transform_values { |fields| fields.map { |f| [f.name, custom_field[f.name]] }.to_h }
                                         .transform_keys { |data_source| LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i] }

          get_source_values(custom_field_hash)
        end
      end

      def transform_template_id_changes
        template_id = @central_changes[:template_id]
        @central_changes[:document_template_id] = [template_id[0], template_id[1]]
        @central_changes.delete(:template_id)
      end

      def transform_version_id_changes
        version_id = @central_changes[:version_id]
        @central_changes[:version] = [version_id[0], version_id[1]]
        @central_changes.delete(:version_id)
      end

      def append_status_id_changes
        status = @central_changes[:status]
        @central_changes[:status_id] = [self.class.statuses[status[0]], self.class.statuses[status[1]]]
      end

      def append_storage_app_name_changes
        storage_app_id = @central_changes[:storage_app_id]
        @central_changes[:storage_app_name] = [storage_app_name(storage_app_id[0]), storage_app_name(storage_app_id[1])]
      end

      def append_custom_field_changes
        return unless Account.current.esm_doc_list_view?
        return if flexifield&.previous_changes.blank?

        changes = extract_custom_field_changes
        @central_changes[:custom_fields] = changes if changes.present?
      end

      def extract_custom_field_changes
        fields_by_column = custom_form.fields.index_by(&:column_name)

        flexifield.previous_changes.each_with_object([]) do |(type_column, values), changes|
          next unless type_column.start_with?('cf_')

          collect_changed_fields(values, fields_by_column, changes)
        end
      end

      def collect_changed_fields(values, fields_by_column, changes)
        old_hash, new_hash = values.map { |v| v || {} }
        changed_columns = (old_hash.keys | new_hash.keys).select { |col| old_hash[col] != new_hash[col] }

        changed_columns.each do |column_name|
          field = fields_by_column[column_name]
          next if field.blank?

          changes << build_field_change_entry(field, old_hash[column_name], new_hash[column_name])
        end
      end

      def build_field_change_entry(field, old_value, new_value)
        entry = { id: field.id, column: field.column_name, label: field.label, name: field.name, type: field.type_as_token }
        entry[:value] = format_change_value(field, old_value, new_value)
        entry[:data_source] = field.field_options[:data_source] if field.lookup_field?
        entry
      end

      def format_change_value(field, old_value, new_value)
        if field.type_as_token.to_s == 'dropdown'
          [format_dropdown_change(field, old_value), format_dropdown_change(field, new_value)]
        elsif field.lookup_field?
          [format_lookup_change(field, old_value), format_lookup_change(field, new_value)]
        else
          [old_value, new_value]
        end
      end

      def format_dropdown_change(field, choice_id)
        return nil if choice_id.blank?

        choice = field.choices.find { |c| c.id == choice_id }
        return nil if choice.blank?

        { id: choice.id, label: choice.value }
      end

      def format_lookup_change(field, lookup_id)
        return nil if lookup_id.blank?

        # Lookup values need to be resolved from the data source
        data_source = field.field_options[:data_source]
        source_token = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source.to_i]
        resolved = get_source_values({ source_token => { field.name => lookup_id } })
        resolved[field.name]
      end
    end
  end
end
