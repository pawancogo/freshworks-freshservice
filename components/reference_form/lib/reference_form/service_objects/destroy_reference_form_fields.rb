# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class DestroyReferenceFormFields
      def initialize(scoper, form, params)
        @fields = scoper
        @form = form
        @params = params
      end

      def call
        if @params[:id].present?
          response = destroy_reference_form_field
          return response if response.is_a?(Hash) && response.dig(:error)
          fetch_associations_and_destroy([@params[:id]], true)
        else
          destroy_reference_form_fields
          fetch_associations_and_destroy(@params[:ids])
        end
      end

      private

      def destroy_reference_form_field
        field = get_shared_field
        return empty_field_error if field.nil?
        soft_destroy_shared_field(field)
      end

      def destroy_reference_form_fields
        soft_destroy_shared_fields
      end

      def soft_destroy_shared_field(field)
        # This is pushing to central and we are also pushing to central in fetch_associations_and_destroy worker. Need to avoid one of them.
        @form.update_field field.id, { deleted: true, field_options: { **field.field_options, active: false }}
      end

      def soft_destroy_shared_fields
        processed_ids = []
        ids_set = @params[:ids].to_set
        @form.fields.each do |field|
          next unless ids_set.include?(field.id) || field.field_options['update_in_progress'] == 'true'
          field.deleted = true
          processed_ids << field.id
          set_reference_atts(field)
        end
        @form.save if processed_ids.size > 0
        return { error: true, failed_ids: @params[:ids] - processed_ids } if processed_ids.size != @params[:ids].size
      end

      def fetch_associations_and_destroy(field_ids, skip_central_push = false)
        SidekiqWorker.enqueue(ReferenceForm::ReferenceFormFieldsWorker, { reference_fields_service: @params[:reference_fields_service], field_ids: field_ids, form_id: @form.service_form_id, skip_central_push: skip_central_push, workspace_id: @form.workspace_id })
      end

      def get_shared_field
        field_to_destroy = @fields.find { |field| field.id == @params[:id] }
        field_to_destroy
      end

      def empty_field_error
        { error: true, message: I18n.t('sr_shared_fields.no_shared_field_found'), status: :not_found }
      end

      def set_reference_atts(field)
        field.field_options[:reference_attributes] = { **JSON.parse(field.field_options[:reference_attributes]), deleted: field.deleted }.to_json
      end
    end
  end
end
