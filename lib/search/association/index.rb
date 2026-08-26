# frozen_string_literal: true
module Search
  module Association
    module Index
      extend ActiveSupport::Concern

      included do
        after_commit :update_association_es, on: [:update], if: :update_association_es?
      end

      # To use update by query search indexing, make changes with force_query and query_attributes. Eg. update_association_es(force_query = false, query_attributes = [])
      # force_query Eg. A location's name is updated, causing requester_location_name to be reindexed.
      # update_association_es(true, [:location_id]) is called for all the users with the updated location.
      def update_association_es
        association_module = Search::Association::Constants::MODULE_MAPPINGS[self.class.to_s]
        # return update_by_query(association_module, query_attributes) if update_by_query?(force_query)
        update_by_write(association_module)
      end

      private

      # Returns false as default. Override in included model.
      def update_association_es?
        false
      end

      def update_by_write(association_module)
        write_params = custom_write_params
        "Search::Association::Constants::#{association_module}_WRITE".constantize.each do |assc|
          next unless search_reindex_enabled?(assc[:module])
          message = {
            module_type: assc[:module],
            attribute: assc[:attribute] || write_params[:attribute],
            value: write_params[:value]
          }.merge(assc.slice(*Search::Association::Constants::MESSAGE_KEYS))
          message[:joins] = assc[:joins] || write_params.dig(:joins, assc[:module])
          message[:conditions] = write_params.dig(:conditions, assc[:module], message[:attribute])
          next if message[:conditions].blank?
          SidekiqWorker.enqueue(SearchV2::BulkSearchIndex, message)
        end
      end

      def search_reindex_enabled?(assc_module)
        return false unless %i(tickets itil_changes releases).include?(assc_module)

        case assc_module
        when :tickets
          true
        when :itil_changes
          Account.current.features_included?(:itil_modules)
        else # :releases comes here, add :problems when required.
          Account.current.features_included?(:itil_modules)
        end
      end

      # Returns {} as default. Override in included model.
      def custom_write_params
        {}
      end

      # force_query is used when there are no model changes but the associated entity of the model got updated.
      # force_query Eg. A location's name is updated, causing requester_location_name to be reindexed. All the users with the updated location will have to update association es.
      # def update_by_query?(force_query)
      #  force_query || (UPDATE_BY_QUERY_MODULES.include?(self.class.to_s) && update_association_es?)
      # end

      # update_by_query search API supports updation of max 3 attributes at a time. It also doesn't support updation of array type attributes.
      # def update_by_query(association_module, query_attributes)
      #   "Search::Association::Constants::#{association_module}_UPDATE_PAYLOADS".constantize.each do |attribute, payload_map|
      #     next unless @model_changes&.include?(attribute) || query_attributes&.include?(attribute)
      #     payload = build_payload(association_module, payload_map).to_json
      #     SearchService::Client.new(Account.current.id).update_by_query(payload, 'ticketanalytics')
      #   end
      # end

      # payload Eg. { freshquery: "requester_id: 1234", values: {requester_vip: true} }
      # def build_payload(association_module, payload_map)
      #   values = {}
      #   payload_map.each { |k, v| values[k] = send(v) }
      #   { freshquery: "Search::Association::Constants::#{association_module}_FRESHQUERIES".constantize[:tickets] % { id: id }, values: values }
      # end
    end
  end
end
