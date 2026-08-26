# frozen_string_literal: true
module Itam
  module Change
    class ImpactedServicesAnalyzer < BaseWorker
      sidekiq_options queue: :impacted_service_analyser
      def perform(args)
        Rails.logger.info("worker=Change::ImpactedServicesAnalyzer, account_id=#{Account.current.id}, message=associating impacts for change, args=#{args.inspect}")
        init(args)
        process
      rescue => e
        log_exception(e)
      end

      private

      def init(args)
        args.deep_symbolize_keys!
        set_system_user
        initialize_variables(args)
      end

      def initialize_variables(args)
        @args = args
        @change = load_change(args[:id])
        # Example hash: { 1: <CmdbImpactedBusinessService record> }
        @ci_impacts = @change.impacted_itam_services.index_by(&:item_id)
      end

      def set_system_user
        Account.current.system_user_from_cache&.make_current
      end

      def load_change(id)
        Account.current.itil_changes.find(id)
      end

      def process
        add_impacted_services
        remove_impacted_services
        associate_cis
      end

      def add_impacted_services
        added_ci_hash.each do |entry|
          ci_type_query_param_key = Itam::Cmdb::Request::ITEM_TYPE_TO_ATTRIBUTE[entry[:item_type]] # Get CI type based query param for resource ID
          impacts = get_current_impacts(entry[:item_id], ci_type_query_param_key)
          impacts.each { |id| @ci_impacts[id] = true } if impacts.present? # Updating current impacts received from D42
        end
      end

      def added_ci_hash
        scope = @change.cmdb_requests.where('added_by = ?', Itam::Cmdb::Request::ADDED_BY[:user])
        scope = scope.where('item_id NOT IN (?)', @args[:assets_removed].pluck(:item_id)) if @args[:assets_removed].present?
        scope.map { |r| { item_id: r.item_id, item_type: r.item_type } }
      end

      def get_current_impacts(ci_id, ci_type_query_param_key)
        # D42 API call
        query_params = { types: Itam::Constants::IMPACTED_SERVICES_APPLICABLE_TYPES, "#{ci_type_query_param_key}": ci_id }
        impacted_cis = Itam::Cache::ImpactedService.fetch_data(query_params)
        Rails.logger.error("message=error occurred in D42 CI impacts response, account_id=#{Account.current.id}, response=#{impacted_cis}") && return if impacted_cis.dig('errors').present?
        impacted_cis.dig('associations')&.map { |entry| entry['id'].to_i } || []
      end

      # Remove impacts if not found
      def remove_impacted_services
        return if @args[:assets_removed].blank?
        @args[:assets_removed].each do |entry|
          ci_type_query_param_key = Itam::Cmdb::Request::ITEM_TYPE_TO_ATTRIBUTE[entry[:item_type]] # Get CI type based query param for resource ID
          impacts = get_current_impacts(entry[:item_id], ci_type_query_param_key)
          cache_business_services_for_removal(impacts) # Cache item names before deletion for central push
          impacts.each { |id| destroy_service_impacts(id) } if impacts.present?
        end
        clear_stale_requests # If no user added associations exist, and impacts for the dissociated assets are updated to 1, stale impacts remain. This is to handle that scenario.
      end

      def clear_stale_requests
        return if added_ci_hash.blank? && @ci_impacts.blank?
        cache_business_services_for_removal(@ci_impacts.keys) # Cache item names before deletion for central push
        @ci_impacts.each do |ci_id, _record|
          destroy_service_impacts(ci_id) # Delete if no user associations exist, yet stale impacts remain
        end
      end

      def cache_business_services_for_removal(business_services_ids)
        already_fetched_ids = Itam::Cache::ConfigItem.fetch_data_from_cache('item_data')&.dig(:business_services)&.keys || []
        business_services_ids -= already_fetched_ids
        return if business_services_ids.blank?
        Itam::Cache::ConfigItem.fetch_data({business_services: [business_services_ids]})
      end

      def destroy_service_impacts(ci_id)
        @ci_impacts[ci_id].destroy! && @ci_impacts.delete(ci_id) if added_by_impacted_service_analyser?(ci_id)
      end

      def added_by_impacted_service_analyser?(item_id)
        return false if @ci_impacts[item_id] == true || @ci_impacts[item_id].blank? # mark current impacts, shouldn't remove the BS that are added in the current transaction
        @ci_impacts[item_id].added_by_impacted_service_analyser? # Checks if added by is 1, i.e impacted service analyser
      end

      def associate_cis
        cache_business_services_for_removal(@ci_impacts.keys) # Cache item names before association for central push
        attrs = {
          type: Itam::Cmdb::Request::ITEM_TYPE[:business_services],
          businessapp_ids: @ci_impacts.select { |_, val| val == true }.keys.join(','),
          added_by: Itam::Cmdb::Request::ADDED_BY[:impacted_service_analyser],
          delete_stale_impacts: true
        }
        @change.update!(device42_cmdb_requests_attributes: attrs)
      end

      def log_exception(exception)
        Rails.logger.tagged("ImpactedServiceAnalyser-#{Account.current.try(:id)}") { Rails.logger.error "Exception Occurred: #{self.class.name}: #{exception.message} \nBacktrace: #{exception.backtrace.join('\n')}" }
      end
    end
  end
end
