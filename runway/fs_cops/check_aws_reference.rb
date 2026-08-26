# lib/rubocop/cop/security/aws_reference_check.rb
# frozen_string_literal: true

module RuboCop
  module Cop
    class CheckAwsReference < RuboCop::Cop::Base
      MSG = 'Avoid direct AWS SDK references. Use the AWS wrapper instead.'

      def_node_matcher :aws_reference?, <<~PATTERN
        {
          (const (const nil? :Aws) _)
          (const (const nil? :AWS) _)
          (send nil? :require (str #aws_sdk_require?))
          (send nil? :require (str "aws"))
          (send _ :aws_config)
        }
      PATTERN

      def on_const(node)
        return unless aws_reference?(node)
        add_offense(node)
      end

      def on_send(node)
        return unless aws_reference?(node)
        add_offense(node)
      end

      private

      def aws_sdk_require?(str)
        str.start_with?('aws-sdk')
      end
    end
  end
end
