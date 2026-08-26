# frozen_string_literal: true

module DocumentGenerator
  module Services
    class FormBuilderService < ApplicationService
      attr_reader :template, :form_params, :form, :errors, :deleted_column_names, :deleted_choice_ids

      def initialize(template:, form_params:)
        @template = template
        @form_params = form_params&.deep_symbolize_keys || {}
        @errors = []
        @deleted_column_names = []
        @deleted_choice_ids = []
      end

      def call
        return Result.success(nil) if form_params.blank?
        return Result.success(nil) if form_params[:fields].blank? && form_params[:deleted_field_ids].blank?

        @form = template.form || template.build_form(account_id: Account.current.id)
        @form.name = "#{template.name} Form"

        process_fields
        return Result.failure(errors) if errors.present?

        Result.success(template.reload.form)
      rescue StandardError => e
        Result::ErrorHandler.call(e, silent: true)
      end

      private

      def process_fields
        delete_fields(form_params[:deleted_field_ids])

        new_fields, existing_fields = (form_params[:fields] || []).partition { |f| f[:id].nil? }
        create_fields(new_fields)
        update_fields(existing_fields)

        form.save!
        enqueue_field_value_cleanup
        enqueue_choice_deletion_cleanup
      end

      def delete_fields(field_ids)
        return if field_ids.blank?

        fields_to_delete = form.fields.select { |f| field_ids.include?(f.id) }
        @deleted_column_names = fields_to_delete.filter_map(&:column_name)

        if fields_to_delete.length == form.fields.length
          form.bulk_update_fields(fields: [])
        else
          fields_to_delete.each { |f| form.delete_field(f.id, false) }
        end
      end

      def enqueue_field_value_cleanup
        return if deleted_column_names.blank?

        SidekiqWorker.enqueue(
          DocumentGenerator::FieldValueCleanupWorker,
          cleanup_type: :field_deletion,
          template_form_id: form.id,
          column_names: deleted_column_names,
          created_before: Time.now.utc.iso8601
        )
      end

      def enqueue_choice_deletion_cleanup
        return if deleted_choice_ids.blank?

        deleted_choice_ids.each do |choice_id|
          SidekiqWorker.enqueue(
            DocumentGenerator::FieldValueCleanupWorker,
            cleanup_type: :choice_deletion,
            template_form_id: form.id,
            choice_id: choice_id
          )
        end
      end

      def create_fields(field_params)
        return if field_params.blank?

        fields = field_params.map { |f| build_field_hash(f) }
        FormHelper.unique_field_names(form, fields)
        form.fields = fields
      end

      def build_field_hash(params)
        {
          label: params[:label],
          type: DocumentTemplateForm::NAME_TO_TYPE[params[:type]],
          required: params[:required],
          column_type_blob: true,
          default: false
        }.tap do |field|
          field[:position] = params[:position] if params.key?(:position)
          field[:field_options] = build_field_options(params)
          field[:choices] = params[:choices] if FormHelper.choice_field_type?(params[:type])
        end
      end

      def build_field_options(params)
        options = {}
        options[:api_name] = params.dig(:field_options, :api_name) if params.dig(:field_options, :api_name).present?
        options.merge!(FormHelper.build_lookup_options(params[:field_options])) if FormHelper.lookup_field_type?(params[:type])
        options
      end

      def update_fields(field_params)
        fields_by_id = form.fields.index_by(&:id)

        field_params.each do |params|
          field = fields_by_id[params[:id]]
          next unless field

          update_params = build_update_params(field, params)
          form.update_field(field.id, update_params, false) if update_params.present?
        end
      end

      def build_update_params(field, params)
        {}.tap do |update|
          update[:required] = params[:required] if params.key?(:required)
          update[:position] = params[:position] if params.key?(:position)
          update[:choices] = build_choice_updates(params) if params.key?(:deleted_choice_ids) || params.key?(:choices)
          update[:field_options] = build_update_field_options(field, params) if lookup_field?(field, params)
        end
      end

      def build_update_field_options(field, params)
        # Merge with existing field_options, then apply new lookup options
        updated_options = field.field_options
                               .symbolize_keys
                               .merge(FormHelper.build_lookup_options(params[:field_options]))

        # Remove display_attribute for all data sources except all_users
        data_source_id = updated_options[:data_source].to_i
        updated_options.delete(:display_attribute) unless data_source_id == ::LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]
        updated_options
      end

      def build_choice_updates(params)
        deleted_ids = params[:deleted_choice_ids] || []
        @deleted_choice_ids.concat(deleted_ids) if deleted_ids.present?
        incoming = (params[:choices] || []).reject { |c| deleted_ids.include?(c[:id]) }
        deletions = deleted_ids.map { |id| { id: id, _destroy: true } }

        incoming + deletions
      end

      def lookup_field?(field, params)
        params.key?(:field_options) && DocumentTemplateForm::TYPE_TO_NAME[field.type] == :lookup
      end
    end
  end
end
