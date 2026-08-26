# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class FieldStateService
      include ::ReferenceForm::ValidationHelper

      def initialize(form, params)
        @form = form
        params[:ids].present? && @ids = params[:ids].to_set
        @id = params[:id].presence
        @central_changes = {}
        @processed_ids = []
      end

      def archive_fields
        @form.fields.each do |field|
          next if not_eligible_to_archive?(field)
          change_archive_attrs(field, true)
          set_reference_atts(field)
        end
        save_and_push_to_central_if_needed
      end

      def unarchive_fields
        @form.fields.each do |field|
          next if not_eligible_to_unarchive?(field)
          change_unarchive_attrs(field, true)
          set_reference_atts(field)
        end
        save_and_push_to_central_if_needed
      end

      def archive_field
        field = @form.find_field_by(:id, @id)
        change_archive_attrs(field, false)
        update_form_field(field)
      end

      def unarchive_field
        field = @form.find_field_by(:id, @id)
        change_unarchive_attrs(field, false)
        update_form_field(field)
      end

      private

      def update_form_field(field)
        update_response = @form.update_field(field.id, field.as_json, true)
        update_response
      end

      def not_eligible_to_archive?(field)
        !@ids.include?(field.id) || field.deleted || field.archived? || field.content_field? || field.update_in_progress?
      end

      def not_eligible_to_unarchive?(field)
        !@ids.include?(field.id) || field.deleted || !field.archived? || field.update_in_progress? || rte_field_unarchive_blocked?(field)
      end

      def change_archive_attrs(field, capture_central_changes = false)
        field.field_options[:archived] = true
        if capture_central_changes
          @processed_ids << field.id
          @central_changes[field.id] = { changes: { fo_archived: %w[false true] }, operation: :update }
        end
        field
      end

      def change_unarchive_attrs(field, capture_central_changes = false)
        field.field_options[:archived] = false
        if capture_central_changes
          @processed_ids << field.id
          @central_changes[field.id] = { changes: { fo_archived: %w(true false) }, operation: :update }
        end
        field
      end

      def save_and_push_to_central_if_needed
        @form.save && push_changes_to_central if @processed_ids.size > 0
        return { error: true, failed_ids: @ids - @processed_ids } if @processed_ids.size != @ids.size
      end

      def fields_central_service
        ReferenceForm::ServiceObjects::ReferenceFormFieldsCentralService.to_s
      end

      def push_changes_to_central
        SidekiqWorker.enqueue(ReferenceForm::ReferenceFormFieldsWorker, { reference_fields_service: fields_central_service, central_changes: @central_changes, form_id: @form.service_form_id, workspace_id: @form.workspace_id })
      end

      def set_reference_atts(field)
        field.field_options[:reference_attributes] = { **JSON.parse(field.field_options[:reference_attributes]), archived: field.field_options[:archived] }.to_json
      end
    end
  end
end
