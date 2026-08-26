# frozen_string_literal: true

module Asset
  module Services
    # Base class for the purpose of finding impacted service nodes traversing
    # the relationship graph of assets.
    #
    # Traverses through all the impacted paths starting from the root item that is passed
    # and finds the impacted service nodes
    class AbstractImpactedServicesFinder
      # This function triggers the logic of traversing the relationships
      #
      # returns impacted services that were found during the traversal.
      def find_impacted_services
        raise StandardError, 'Method not implemented'
      end

      private

      # initialize variables required for traversing with the supplied arguments
      #
      # args - an hash object containing the following attributes
      #   * account - account in which the impacted services has to be found, if not given current account will be taken by default
      #   * level - level upto which the traversal has to be done.
      #   * root - root item from which relationship graph has to be traversed.
      #
      # current_level - variable which tracks the level that is currently traversed.
      # impacted_services - an hash containing the result nodes
      def initialize(args)
        @account = args[:account] || Account.current
        @impacted_services = {}
        @current_level = 0
        @max_level = args[:level]
        prepare_root_node(args[:root])
      end

      protected

      attr_reader :max_level, :current_level, :account, :impacted_services

      # This function can be overridden in child class.
      # This function is responsible for traversing through the relations.
      def populate_immediate_impacted_nodes
        raise StandardError, 'Method not implemented'
      end

      # This method can be overridden to initialize the root node.
      def prepare_root_node(item)
        raise StandardError, 'Method not implemented'
      end

      # This method stores the supplied item to result if its a service
      def populate_impacted_services(item)
        impacted_services[item.id] = result_attributes(item) if item.is_a?(Cmdb::ConfigItem) && item.services?
      end

      # This method extracts the required information for the result from the supplied item.
      def result_attributes(item)
        Asset::ConfigItemBlueprint.render_as_hash(item, view: :impacted_services_result, level: current_level)
      end
    end
  end
end
