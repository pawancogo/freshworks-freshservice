# frozen_string_literal: true

module ReferenceForm
  module ServiceObjects
    class UpdateField < ReferenceForm::ServiceObjects::CreateField
      attr_reader :field

      def initialize(params, form, field)
        super(params, form)
        @field = field
        @validator = ReferenceForm::FieldValidation.new(params, {action: action}, @field)
      end

      def call
        return build_response(false, validator, error_options_present: true) unless validator.valid?
        update_field
      end

      def action
        :update
      end

      private

      def update_field
        @attributes = sanitize_attributes
        update_options = build_update_options
        @field = form.update_field(field.id, update_options)
        # Enqueue sync worker for choice changes in dropdown fields
        enqueue_derived_field_sync_worker if field.errors.none? && !@attributes[:skip_derived_field_sync]
        build_response(field.errors.none?, field, error_options_present: false, background_operation: needs_async_update?)
      end

      def sanitize_attributes
        ReferenceForm::ServiceObjects::SanitizeField.new(attributes, field).call
      end

      def build_update_options
        if needs_async_update?
          enqueue_background_update
          { field_options: field.field_options.merge(update_in_progress: true) }
        else
          attributes
        end
      end

      def needs_async_update?
        return @needs_async_update if defined?(@needs_async_update)
        @needs_async_update = label_changed?
      end

      def label_changed?
        label_value_attribute = field.content_field? ? attributes.dig(:field_options, :content_name) : attributes[:label]
        label_value_attribute.present? && label_value_attribute != field.label_value
      end

      def enqueue_background_update
        SidekiqWorker.enqueue(ReferenceForm::ReferenceFormFieldsWorker, attributes.merge(field_id: field.id, workspace_id: workspace_id))
      end

      def enqueue_derived_field_sync_worker
        SidekiqWorker.enqueue(DerivedFieldSyncWorker, {
          reference_field_id: field.id,
          reference_form_id: form.service_form_id,
          workspace_id: workspace_id
        })
      end
    end
  end
end
