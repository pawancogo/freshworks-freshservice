# frozen_string_literal: true
module ReferenceForm
  module ServiceObjects
    class CreateField
      attr_reader :attributes, :form, :validator, :link_attributes, :field, :workspace_id, :link_unlink_field_service

      def initialize(params, form)
        @validator = ReferenceForm::FieldValidation.new(params, {action: action})
        @form = form
        @attributes = params.deep_dup.to_h.with_indifferent_access
        @link_attributes = @attributes.delete(:link)
        @workspace_id = @attributes.delete(:workspace_id)
        @link_unlink_field_service = @attributes.delete(:link_unlink_field_service)
      end

      def call
        return build_response(false, validator, error_options_present: true) unless validator.valid?
        create_field
      end

      def action
        :create
      end

      private

      def build_response(success_status, item, error_options_present:, background_operation: false)
        ReferenceForm::ServiceObjects::FieldResponse.new(success_status, item, error_options_present, background_operation)
      end

      def create_field
        @attributes = sanitize_attributes
        @field = form.create_field(attributes)
        if @field.errors.any?
          build_response(false, @field, error_options_present: false)
        else
          enqueue_link_job if link_attributes.present?
          build_response(true, @field, error_options_present: false)
        end
      end

      def sanitize_attributes
        ReferenceForm::ServiceObjects::SanitizeField.new(attributes).call
      end

      def enqueue_link_job
        @link_attributes.merge!(field_id: field.id, workspace_id: workspace_id, link_unlink_field_service: link_unlink_field_service, action: :link)
        SidekiqWorker.enqueue(ReferenceForm::FieldLinkUnlinkWorker, @link_attributes)
      end
    end
  end
end
