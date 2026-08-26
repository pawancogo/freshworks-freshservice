# frozen_string_literal: true

module Runway
  module FsCops
    module IntegrationSpec
      # This cop ensures that integration spec files:
      # 1. Include `type: :request` metadata in their top-level `describe` block.
      # 2. Do not require `rails_helper` or `spec_helper` (should use `integration_spec_helper`).
      class MandateHelperAndType < RuboCop::Cop::Base
        INTEGRATION_SPEC_FILE_REGEX = %r{\A(spec/integration/.*_spec\.rb|components/[^/]+/integration_spec/.*_spec\.rb)\z}.freeze
        MANDATE_REQUEST_TAG_MSG = 'Integration spec file must include `type: :request` metadata.'
        FORBIDDEN_HELPER_MSG = 'Integration spec file should require `integration_spec_helper` instead of `%<helper>s`.'
        FORBIDDEN_HELPERS = %w[rails_helper spec_helper spec_helper_selector].freeze

        def on_new_investigation
          return unless integration_spec_file?

          node = rspec_describe_node
          add_offense(node, message: MANDATE_REQUEST_TAG_MSG) if node && !request_type_metadata?(node)

          check_invalid_requires
        end

        private

        def rspec_describe_node
          processed_source.ast&.each_node(:send)&.find do |node|
            node.method?(:describe) && node.receiver&.const_name == 'RSpec'
          end
        end

        def request_type_metadata?(describe_node)
          describe_node.arguments.any? do |arg|
            next unless arg.hash_type?

            arg.pairs.any? do |pair|
              pair.key.value == :type && pair.value.value == :request
            end
          end
        end

        def check_invalid_requires
          require_nodes.each do |node|
            path = node.arguments.first&.value
            next unless path.is_a?(String)

            filename = path.split('/').last
            add_offense(node, message: format(FORBIDDEN_HELPER_MSG, helper: filename)) if FORBIDDEN_HELPERS.include?(filename)
          end
        end

        def require_nodes
          processed_source.ast&.each_node(:send)&.select do |node|
            %i[require require_relative].include?(node.method_name)
          end || []
        end

        def integration_spec_file?
          relative_file_path.match?(INTEGRATION_SPEC_FILE_REGEX)
        end

        def relative_file_path
          Pathname.new(processed_source.file_path).relative_path_from(Pathname.pwd).to_s
        end
      end
    end
  end
end
