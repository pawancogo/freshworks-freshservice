# frozen_string_literal: true

module Cmdb
  module Requests
    module Analyzer
      module ImpactedServicesAnalyzerHelper
        include Retryable

        private

        def associate_impacted_services(requestable, impacted_service_ids)
          set_asset_association_event_information
          Retryable.execute(max_attempts: 3, error_classes: [ActiveRecord::RecordNotUnique], error_log_params: error_log_params) do
            return if impacted_service_ids.blank? || requestable.cmdb_impacted_services.reload.count >= Cmdb::CmdbConstants::CMDB_REQUEST_MAX_LIMIT
            attached_service_ids = requestable.cmdb_impacted_services.pluck(:item_id)
            Rails.logger.debug("impacted Services attached: #{attached_service_ids}")
            attachable_service_ids = (impacted_service_ids - attached_service_ids)
            Rails.logger.debug("Association Service - association happening for requestable:#{requestable.id}, services to be associated - #{attachable_service_ids}")
            attachable_service_ids = attachable_service_ids.slice(0, Cmdb::CmdbConstants::CMDB_REQUEST_MAX_LIMIT - attached_service_ids.length)
            requestable.update!(cmdb_requests_attributes: cmdb_services_request_attributes(attachable_service_ids))
          end
        end

        def dissociate_missing_services(requestable, excluded_service_ids)
          requestable.cmdb_impacted_services.impacted_service_analyzer_requests.where.not(item_id: excluded_service_ids).find_each(batch_size: 300) do |cmdb_request|
            cmdb_request.destroy!
          end
        end

        def find_impacted_services(root_item = item)
          Asset::Services::ImpactedServiceRelationsProcessor.new({ root: root_item, node_type: root_item.class.to_s, level: Cmdb::CmdbConstants::CMDB_REQUEST_IMPACT_ANALYZER_MAX_ANALYSIS_LEVEL }).find_impacted_services.map! { |x| x[:asset_id] }
        end

        def load_requestable(id, type)
          case type
          when 'Helpdesk::Ticket'
            return current_account.tickets.find(id)
          end
        end

        def cmdb_services_request_attributes(service_ids)
          {
            'cmdb_request_type' => 'service',
            'item_ids' => service_ids.join(','),
            'added_by' => Cmdb::Request::ADDED_BY[:impacted_service_analyser]
          }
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
end
