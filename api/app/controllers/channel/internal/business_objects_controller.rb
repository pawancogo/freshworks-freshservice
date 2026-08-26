# frozen_string_literal: true

module Channel
  module Internal
    class BusinessObjectsController < ::Itil::BusinessObjectsController
      include Channel::Internal::InternalServicesConcern
      before_action :require_feature

      def index
        @business_objects = current_account.business_objects.where(id_field: true)
                                          .map { |obj| { id: obj.id, title: obj.title, workspace_id: obj.workspace_id } }

        @response_data = { business_objects: @business_objects }
        render '/response'
      end

      def filter_records
        @response_data = fetch_lego_records(@item.lego_entity_id, params[:next_page_link].presence, get_lego_entity, @filter_params, true)
        render_service_errors and return if !@response_data
        render_public_error(@response_data, 400) and return if @response_data[:error].present?
        process_records(get_lego_entity)
        set_next_page_link_header
        render '/response'
      end

      private

      def process_records(lego_entity)
        @response_data[:records] = @response_data[:records].map do |record|
          record[:data] = process_record_response(record[:data])
          record[:identity_field_value] = record[:data][lego_entity.form_options['fs_identity_fields']&.to_sym]
          record[:bo_display_id] = record[:data][:bo_display_id]
          record.tap { |r| r.delete(:id) }
        end
      end

      def require_feature
        render_request_error(:require_feature, 403) unless Account.current.features_included?(:business_object)
      end

      def validate_query_params
        render_error_and_return(:blank_query, :bad_request) if params[:query].blank?
        super
      end
    end
  end
end
