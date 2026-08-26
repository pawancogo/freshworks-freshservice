# frozen_string_literal: true
module ServiceCatalog
  module ServiceObjects
    class SharedFieldAssociationsService
      PAGE_SIZE = 100
      LINKED_SERVICE_ITEMS_PAGE_SIZE = 30

      def initialize(args)
        @form_id = args[:form_id]
        @field_id = args[:field_id]
      end

      def get_field_associations_count
        associations_count = ServiceCatalog::ReferenceForm::get_field_associations_count(@form_id, @field_id)
        associations_count.dig(:item, :count) || 0
      end

      def get_field_associations
        # MSP_SC_TODO: Temporary change requested by FormServ team. When account mode is MSP, need fetch all associations based on applicable_to_workspace_id
        service_form_ids = []
        @associations = ServiceCatalog::ReferenceForm.get_field_associations(@form_id, @field_id)
        (@associations.dig(:item, :data) || []).each do | derived_field |
          service_form_ids << derived_field['derived_form_id']
        end
        { ids: service_form_ids, next_token: retrieve_next_token, prev_token: retrieve_prev_token }
      end

      def modify_field_associations(callback_on_item = nil)
        count = get_field_associations_count
        service_form_ids = []
        while count > 0 do
          derived_field_map = {}
          count -= 100
          @associations = ServiceCatalog::ReferenceForm::get_field_associations(@form_id, @field_id, { next_token: retrieve_next_token , page_size: PAGE_SIZE })
          (@associations.dig(:item, :data) || []).each do | derived_field |
            derived_field_map[derived_field['derived_form_id']] = [] if derived_field_map[derived_field['derived_form_id']].nil?
            derived_field_map[derived_field['derived_form_id']].push(derived_field['derived_field_id'])
          end
          service_form_ids << derived_field_map.keys
          invoke_field_associations(derived_field_map, callback_on_item) unless callback_on_item.nil?
        end
        service_form_ids.flatten
      end

      def fetch_paginated_associations(prev_token = nil, next_token = nil, per_page = nil)
        service_form_ids = []
        @associations = ServiceCatalog::ReferenceForm.get_field_associations(@form_id, @field_id, link_params(prev_token, next_token, per_page))
        (@associations.dig(:item, :data) || []).each do | derived_field |
          service_form_ids << derived_field['derived_form_id']
        end
        { ids: service_form_ids, next_token: retrieve_next_token, prev_token: retrieve_prev_token }
      end

      def filter_linked_form_ids(derived_form_ids)
        begin
          linked_form_ids = Set.new()
          response = ServiceCatalog::ReferenceForm.associations_status(@form_id, @field_id, { 'derived_form_ids': derived_form_ids }.to_json)
          (response.dig(:item, :form_association_status) || []).each { |association| linked_form_ids << association['derived_form_id'] if association['associated'] == true }
          return linked_form_ids
        rescue => exception
          Rails.logger.error "Error when fetching linked associations : #{exception.message}"
          return []
        end
      end

      private

      def invoke_field_associations(derived_field_map, callback_on_item)
        catalog_item_data = Workspace.current.catalog_items.where(service_form_id: derived_field_map.keys)
        catalog_item_data.map { |item| invoke_catalog_item_callback(callback_on_item, item, derived_field_map[item.service_form_id]) } unless catalog_item_data.empty?
      end

      def invoke_catalog_item_callback(callback_on_item, catalog_item_data, derived_field_data)
        derived_field_data.each do | derived_field_id |
          callback_on_item.call(catalog_item_data, derived_field_id)
        end
      end

      def retrieve_next_token
        return unless @associations&.dig(:item, :_links, 'next', 'href')
        return @associations[:item][:_links]['next']['href'][/next_token=([^&]+)/, 1]
      end

      def retrieve_prev_token
        return unless @associations.dig(:item, :_links, 'prev', 'href')
        return @associations[:item][:_links]['prev']['href'][/prev_token=([^&]+)/, 1]
      end

      def link_params(prev_token, next_token, per_page)
        params = { page_size: per_page.nil? ? LINKED_SERVICE_ITEMS_PAGE_SIZE : per_page.to_i }
        next_token.present? ? params[:next_token] = next_token : params[:prev_token] = prev_token
        params
      end
    end
  end
end
