# frozen_string_literal: true
module ServiceCatalog
  module ServiceObjects
    class DestroyMultipleSharedFieldsService
      def initialize(args)
        @field_ids = args[:field_ids]
        @form_id = args[:form_id]
        @skip_central_push = args[:skip_central_push] || false
      end

      def call
        form = Workspace.current.service_catalog_reference_form
        fields_to_destroy = form.fields.filter { |field| @field_ids.include?(field.id) && field.deleted }
        fields_to_destroy.each do | field |
          push_field_to_central(field) unless @skip_central_push
          field.remove_configuration
          ServiceCatalog::ServiceObjects::SharedFieldAssociationsService.new({ field_id: field.id, form_id: @form_id }).modify_field_associations(method(:destroy_derived_fields_and_data))
          form.delete_field field.id
          # Clear cache after deletion
          Workspace.current.clear_service_catalog_shared_field_picklist_from_cache(field.id)
        end
      end

      private

      def push_field_to_central(field)
        field.central_changes = { deleted: [false, true] }
        field.central_v2_operation = :destroy
        field.push_to_central_v2
      end

      def destroy_derived_fields_and_data(item, derived_field_id)
        begin
          derived_field = item.fields.find { |field| field.id == derived_field_id }
          item.update_field derived_field.id, { deleted: true } unless derived_field.nil?
          NullifyCustomFields::CatalogFormservDelete.new().perform({ item_id: item.id })
        rescue => e
          Rails.logger.error "Error for derived field deletion #{Account.current.id}: #{e.message} \n #{e.backtrace}"
        end
      end
    end
  end
end
