# frozen_string_literal: true

module Itam
  module Ticket
    module ImpactedServicesAnalyzerHelper
      include Retryable

      private

      def associate_impacted_services(requestable, impacted_service_ids)
        set_asset_association_event_information
        Retryable.execute(max_attempts: 3, error_classes: [ActiveRecord::RecordNotUnique], error_log_params: error_log_params) do
          return if impacted_service_ids.blank? || requestable.impacted_itam_services.count >= Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT
          attached_service_ids = requestable.impacted_itam_services.pluck(:item_id)
          attachable_service_ids = (impacted_service_ids - attached_service_ids)
          attachable_service_ids = attachable_service_ids.slice(0, Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT - attached_service_ids.length)
          associate_requestables(attachable_service_ids)
        end
      end

      def associate_requestables(attachable_service_ids)
        requestable.update!(device42_cmdb_requests_attributes: d42_cmdb_request_attributes(attachable_service_ids))
      end

      def dissociate_missing_services(requestable, excluded_service_ids)
        # fetch BS that are going to be removed as part of reanalyzing the impacted services
        cache_business_services_for_removal(requestable, excluded_service_ids)
        requestable.impacted_itam_services.where.not(item_id: excluded_service_ids).find_each(batch_size: 300) do |cmdb_request|
          cmdb_request.destroy!
        end
      end

      def find_impacted_services(item_id, item_type)
        ci_category_query_param_key = Itam::Cmdb::Request::ITEM_TYPE_TO_ATTRIBUTE[item_type] # Get CI type based query param for resource ID
        query_params = { types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES, "#{ci_category_query_param_key}": item_id }
        impacted_cis = Itam::Cache::ImpactedService.fetch_data(query_params)
        Rails.logger.error("message=error occurred in D42 CI impacts response, account_id=#{Account.current.id}, response=#{impacted_cis}") && return if impacted_cis.dig('errors').present?
        impacted_cis&.dig('associations')&.map { |entry| entry['id'] }
      end

      # fetch BS that are going to be removed and store item names in RequestStore for central push
      def cache_business_services_for_removal(requestable, excluded_service_ids)
        item_ids = requestable.impacted_itam_services.where.not(item_id: excluded_service_ids).pluck(:item_id)
        already_fetched_ids = RequestStore.store.dig(:item_data, :business_services)&.keys || []
        item_ids -= already_fetched_ids
        return if item_ids.blank?
        Itam::Cache::ConfigItem.fetch_data({business_services: [item_ids]})
      end

      def load_requestable(id)
        current_account.tickets.find(id)
      end

      def d42_cmdb_request_attributes(service_ids)
        @itil_cis_delegator = ::Itil::CiAssociationsDelegator.new({ businessapp_ids: service_ids })
        { businessapp_ids: @itil_cis_delegator.businessapp_ids, added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser], delete_stale_impacts: true }
      end

      def error_log_params
        {
          action: self.class.name,
          requestable: requestable.id,
          reqestable_type: requestable.class.name
        }
      end

      def set_asset_association_event_information
        RequestStore.store['health_status_event_info'] = event_information
      end
    end
  end
end
