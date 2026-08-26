# frozen_string_literal: true

module DocumentGenerator
  module Services
    # Adapter to convert instance management export data to form_params format.
    # This allows FormBuilderService to handle all form CRUD operations uniformly.
    #
    # Matching logic:
    # 1. Match source field to target field by api_name
    # 2. If target exists with same type -> produce update params (with id)
    # 3. If target exists with different type -> mark for delete, produce create params
    # 4. If target doesn't exist -> produce create params (no id)
    # 5. Mark unmatched target fields for deletion
    # 6. Match choices by internal_name for updates
    class FormImportAdapter
      def self.to_form_params(template, import_hash)
        new(template, import_hash).to_form_params
      end

      def initialize(template, import_hash)
        @template = template
        @import_hash = import_hash&.deep_symbolize_keys || {}
        @source_fields = @import_hash[:fields] || []
      end

      def to_form_params
        return {} if nothing_to_process?

        {
          deleted_field_ids: fields_to_delete.map(&:id),
          fields: fields_to_update.map { |t, s| update_params(t, s) } +
                  fields_to_create.map { |s| create_params(s) }
        }
      end

      private

      attr_reader :template, :source_fields

      def nothing_to_process?
        @import_hash.blank? || (source_fields.empty? && existing_fields.empty?)
      end

      def existing_fields
        @existing_fields ||= template.form&.fields || []
      end

      def target_by_api_name
        @target_by_api_name ||= existing_fields.index_by { |f| f.field_options[:api_name] }.compact
      end

      def source_by_api_name
        @source_by_api_name ||= source_fields.index_by { |f| f[:field_options][:api_name] }.compact
      end

      # Categorize source fields into update/create operations
      def categorize_operations
        @categorize_operations ||= source_fields.each_with_object({ update: [], create: [], delete: Set.new }) do |source, ops|
          api_name = source.dig(:field_options, :api_name)
          target = target_by_api_name[api_name]

          if target.nil?
            ops[:create] << source
          elsif same_type?(source, target)
            ops[:update] << [target, source]
          else
            # Type mismatch: delete old, create new
            ops[:create] << source
            ops[:delete] << api_name
          end
        end
      end

      def fields_to_update
        categorize_operations[:update]
      end

      def fields_to_create
        categorize_operations[:create]
      end

      def fields_to_delete
        delete_fields = categorize_operations[:delete]
        source_fields = source_by_api_name.keys
        target_by_api_name.values.select { |f| delete_fields.include?(f.field_options[:api_name]) || source_fields.exclude?(f.field_options[:api_name]) }
      end

      # Build update params for existing field
      def update_params(target, source)
        params = {
          id: target.id,
          required: source.fetch(:required, target.required),
          position: source.fetch(:position, target.position)
        }
        params[:field_options] = source[:field_options] if lookup_field?(source)
        params.merge!(choice_update_params(target, source[:choices])) if source[:choices].present?
        params
      end

      # Build create params for new field
      def create_params(source)
        params = {
          label: source[:label],
          type: source[:type].to_sym,
          required: source[:required] || false,
          field_options: { api_name: source.dig(:field_options, :api_name) }
        }
        params[:position] = source[:position] if source[:position]
        params[:field_options].merge!(FormHelper.build_lookup_options(source[:field_options])) if lookup_field?(source)
        params[:choices] = source[:choices].map { |c| c.slice(:value, :position, :internal_name) } if choice_field?(source)
        params
      end

      # Build choice updates matching by internal_name
      def choice_update_params(target, source_choices)
        target_choices = target.choices.select { |c| c.internal_name.present? }.index_by(&:internal_name)
        source_names = source_choices.filter_map { |c| c[:internal_name] }.to_set

        choices = source_choices.map do |source|
          existing = target_choices[source[:internal_name]]
          existing ? { id: existing.id, value: source[:value], position: source[:position] } : source.slice(:value, :position, :internal_name)
        end

        deleted_ids = target_choices.reject { |name, _| source_names.include?(name) }.values.map(&:id)

        { choices: choices, deleted_choice_ids: deleted_ids }
      end

      def same_type?(source, target)
        source[:type].to_s == DocumentTemplateForm::TYPE_TO_NAME[target.type].to_s
      end

      def lookup_field?(source)
        FormHelper.lookup_field_type?(source[:type]) && source[:field_options].present?
      end

      def choice_field?(source)
        FormHelper.choice_field_type?(source[:type]) && source[:choices].present?
      end
    end
  end
end
