# frozen_string_literal: true
module Asset
  module Services
    class ImpactedServiceRelationsProcessor < AbstractImpactedServicesFinder
      include Asset::AssociationHelper

      # initialize variables required for traversing with the supplied arguments
      #
      # Usage: ImpactedServiceRelationsProcessor.new(args)
      #
      # args - an hash object containing the following attributes
      #   * account - account in which the impacted services has to be found, if not given current account will be taken by default
      #   * level - level upto which the traversal has to be done.
      #   * root - root item from which relationship graph has to be traversed.
      #   * node_type - type of node that must be considered during the traversal.
      #        example: if the node type is Cmdb::ConfigItem, even if the related nodes has other types(agent, department etc) it will pick paths
      #                 involving only Cmdb::ConfigItem
      #
      # Initializes the following variables required for parsing the relationships
      #   * current_level_node - an hash containing the nodes of the level with which the next set of impacted nodes has to be found.
      #   * next_level_node - an hash containing nodes of the immediate level
      #   * processed_hash - an map of class types and ids. This keeps track of the nodes which is already traversed.
      def initialize(args)
        @processed_hash = {}
        @node_type = args[:node_type]
        @current_level_node = {}
        @next_level_node = {}
        @max_result_count = args[:max_result_count] || Asset::AssetConstants::IMPACTED_SERVICES_DEFAULT_MAX_RESULT_COUNT
        super(args)
      end

      # This function triggers the traversal of the relationship graph for the initialized root item.
      # The logic follows a BFS approach to do the traversal
      #
      # returns an array consisting of hashes representing the information of impacted services.
      def find_impacted_services
        max_level.times do |curr_level|
          break if next_level_node.blank? || impacted_services_count_limit_reached?
          @current_level_node = next_level_node
          @next_level_node = {}
          @current_level = curr_level + 1
          Rails.logger.debug("ImpactedRelationsProcessor - find_impacted_services: processing level #{curr_level} for #{current_level_node}")
          populate_immediate_impacted_nodes
        end
        Rails.logger.debug("ImpactedServiceRelationsProcessor - find_impacted_services: result after finding impacted services: #{impacted_services}")
        return impacted_services.values&.slice(0, max_result_count)
      end

      private

      attr_reader :node_type, :processed_hash, :max_result_count, :current_level_node, :next_level_node

      def prepare_root_node(item)
        populate_nodes(item)
      end

      # executs a query to fetch the relationships of the nodes in current level pertainig to the given stream.
      #
      # arguments of this method
      #   * stream - direction in which the impacting relationships has to be found.
      #   * limit - controls the count of the relations that is fetched via query
      #   * offset - offset from which the results has to be fetched.
      #
      # returns an array of nodes that are related to the nodes of current level.
      def load_direct_relationships(stream, offset, limit)
        account.ci_relationships.includes(:relationship, stream_node_type(stream)).where(conditions(stream, current_level_node)).order(:id).limit(limit).offset(offset)
      end

      # Traverses the impacted nodes of the current level at all the stream directions.
      # and populate the nodes to appropriate hashes.
      def populate_immediate_impacted_nodes
        %w[down up].each do |stream|
          offset = 0
          loop do
            relationships = load_direct_relationships(stream, offset, calculate_query_limit(offset))
            relationships.each do |relationship|
              return if impacted_services_count_limit_reached?
              item = relationship.send(stream_node_type(stream))
              Rails.logger.debug("processing #{stream}stream relation for #{current_level} with #{item&.id} and name as #{item&.name}")
              populate_nodes(item) if next_level_eligible?(item) && relationship.relationship.additional_info["#{stream}stream_impact".to_sym]
            end
            break if relationships.length < 1 || offset + 300 > Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL + 1
            offset += 300
          end
        end
      end

      # This function calculates limit of the results to be fetched from database based on the offset supplied
      def calculate_query_limit(offset)
        ( offset + 300 <= Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL + 1 ) ? 300 : (Asset::RelationshipConstants::MAX_RELATIONSHIPS_PER_LEVEL + 1 - offset)
      end

      # returns a boolean specifying whether the expected result size is reached.
      def impacted_services_count_limit_reached?
        impacted_services.size >= max_result_count
      end

      # checks if the item is eligible to be considered for next level
      #
      #   * item - item whose validity has to be checked
      def next_level_eligible?(item)
        (!item.is_a?(Cmdb::ConfigItem) || item.is_active?) && !already_processed?(item) && valid_type?(item)
      end

      # returns the node that needs to picked from the relation based on the stream.
      def stream_node_type(stream)
        (stream == 'down') ? :secondary : :primary
      end

      # populates the supplied item to the following
      #   1. result node
      #   2. processed nodes
      #   3. next level nodes
      def populate_nodes(item)
        return if item.blank?
        populate_impacted_services(item)
        prepare_next_level_node(item)
      end

      # populate the next level nodes that needs to be used for finding the upcoming impacted services
      def prepare_next_level_node(item)
        @next_level_node = construct_level_nodes(item.id, item.class, next_level_node)
      end

      # constructs the relationship node that eases querying of next set of impacted nodes
      def construct_level_nodes(item_id, type = node_type, nodes = {})
        nodes[type] ||= []
        nodes[type] << item_id
        nodes
      end

      # determine if the item can be added to result and adds it to the result.
      def populate_impacted_services(item)
        (processed_hash[item.class.to_s] ||= {})[item.id] = true
        super(item)
      end

      # returns a boolean specifying whether the supplied item has already been processed or not
      def already_processed?(item)
        processed_hash[item.class.to_s].present? && processed_hash[item.class.to_s][item.id]
      end

      # returns a boolean specifying whether the supplied item is a valid node type.
      #
      # this function always returns true if the node type is not sent along with input.
      def valid_type?(item)
        node_type.nil? || (node_type.present? && node_type == item.class.to_s)
      end
    end
  end
end
