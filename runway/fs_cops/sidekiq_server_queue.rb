# frozen_string_literal: true

require 'yaml'

module RuboCop
  module Cop
    class SidekiqServerQueue < RuboCop::Cop::Base
      MSG = "Avoid using sidekiq server side queue as your worker class's queue. Define a client level queue under this category in config/sidekiq_classification.yml and use that queue."

      def on_class(node)
        class_name, _superclass, body = *node
        return unless class_name && body

        body.each_child_node(:send) do |send_node|
          next unless worker_declaration?(send_node)
          queue_name = send_node.arguments.first&.values.first.children[0].to_s
          next unless disallowed_queue?(queue_name)
          add_offense(send_node, message: MSG)
        end
      end

      private

      def worker_declaration?(node)
        node.method_name == :sidekiq_options && node.arguments? && node.arguments.first&.hash_type?
      end

      def disallowed_queue?(queue_name)
        queue_name && server_queues.key?(queue_name)
      end

      def server_queues
        YAML.load_file(File.expand_path('../../config/sidekiq_classification.yml', __dir__))['classification']
      end
    end
  end
end
