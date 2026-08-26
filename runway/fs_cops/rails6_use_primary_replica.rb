module RuboCop
  module Cop
    # This cop checks for the use of `run_on_all_slaves` or `run_on_slave` or `run_on_master` methods
    # and enforces the use of `run_on_all_replicas` or `run_on_replica` or `run_on_primary` methods instead.
    class Rails6UsePrimaryReplica < Cop
      ALL_SLAVES_MSG = 'Use `run_on_all_replicas` instead of `run_on_all_slaves`'
      SLAVE_MSG = 'Use `run_on_replica` instead of `run_on_slave`'
      MASTER_MSG = 'Use `run_on_primary` instead of `run_on_master`'

      def_node_matcher :run_on_all_slaves?, <<~PATTERN
        (send nil? :run_on_all_slaves ...)
      PATTERN

      def_node_matcher :sharding_run_on_all_slaves?, <<~PATTERN
        (send (const nil? :Sharding) :run_on_all_slaves ...)
      PATTERN

      def_node_matcher :run_on_slave?, <<~PATTERN
        (send nil? :run_on_slave ...)
      PATTERN

      def_node_matcher :sharding_run_on_slave?, <<~PATTERN
        (send (const nil? :Sharding) :run_on_slave ...)
      PATTERN

      def_node_matcher :run_on_master?, <<~PATTERN
        (send nil? :run_on_master ...)
      PATTERN

      def_node_matcher :sharding_run_on_master?, <<~PATTERN
        (send (const nil? :Sharding) :run_on_master ...)
      PATTERN

      def on_send(node)
        if(run_on_all_slaves?(node) || sharding_run_on_all_slaves?(node))
          add_offense(node, message: ALL_SLAVES_MSG)
        elsif(run_on_slave?(node) || sharding_run_on_slave?(node))
          add_offense(node, message: SLAVE_MSG)
        elsif(run_on_master?(node) || sharding_run_on_master?(node))
          add_offense(node, message: MASTER_MSG)
        end
      end

      def autocorrect(node)
        lambda do |corrector|
          if run_on_all_slaves?(node) || sharding_run_on_all_slaves?(node)
            corrector.replace(node.loc.selector, 'run_on_all_replicas')
          elsif run_on_slave?(node) || sharding_run_on_slave?(node)
            corrector.replace(node.loc.selector, 'run_on_replica')
          elsif run_on_master?(node) || sharding_run_on_master?(node)
            corrector.replace(node.loc.selector, 'run_on_primary')
          end
        end
      end
    end
  end
end
