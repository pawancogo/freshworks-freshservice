# frozen_string_literal: true
module RuboCop
  module Cop
    module UnitSpec
      # This cop ensures that unit spec files only require the class under test, and nothing else.
      # This is done to avoid unnecessary dependencies in unit spec files, which can lead to slower test execution

      # Examples:
      #   # Bad
      #     require 'foo/bar'
      #     require 'spec_helper'  # extra require
      #     RSpec.describe Foo::Bar do
      #       # tests
      #     end

      #   # Good
      #     require 'foo/bar'  # only the described class is required
      #     RSpec.describe Foo::Bar do
      #       # tests
      #     end

      class RequireOnlyDescribedClass < Base
        UNIT_SPEC_FILE_REGEX = %r{\A(unit/.*_spec\.rb|components/[^/]+/unit/.*_spec\.rb)\z}.freeze
        REQUIRE_ONLY_DESCRIBED_CLASS_MSG = 'Spec file should require only the described class'
        REQUIRE_NODE_METHODS = %i[require require_relative].freeze

        def on_new_investigation
          return unless unit_spec_file?

          check_invalid_requires
        end

        private

        def check_invalid_requires
          expected_require_path = described_class_require_path
          return if expected_require_path.nil?

          required_nodes.each do |node|
            actual_path = normalize_path(node.arguments.first&.value)
            next if actual_path&.end_with?(expected_require_path)

            add_offense(node, message: REQUIRE_ONLY_DESCRIBED_CLASS_MSG)
          end
        end

        # Determines the expected require path from the described class node in the spec.
        # i.e Foo::Bar => foo/bar
        def described_class_require_path
          class_node = described_class_node
          return unless class_node

          if class_node.const_type?
            convert_const_to_path(class_node)
          elsif class_node.str_type?
            class_node.value.underscore
          end
        end

        def required_nodes
          # load not supported
          @require_nodes = processed_source.ast.each_node(:send).select do |node|
            REQUIRE_NODE_METHODS.include?(node.method_name)
          end
        end

        def described_class_node
          described_node = processed_source.ast&.each_node(:send)&.find { |node| node.method?(:describe) }
          described_node&.arguments&.first
        end

        def convert_const_to_path(node)
          parts = []
          while node&.const_type?
            parts.unshift(node.children[1].to_s)
            node = node.children[0]
          end
          parts.join('/').underscore
        end

        def unit_spec_file?
          # Only files under 'unit/**/*_spec.rb' and 'components/*/unit/**/*_spec.rb' are matched.
          # Update this regex if you need to allow additional directory structures or patterns.
          relative_file_path.match?(UNIT_SPEC_FILE_REGEX)
        end

        def relative_file_path
          Pathname.new(processed_source.file_path).relative_path_from(Pathname.pwd).to_s
        end

        def normalize_path(path)
          return unless path

          normalized_path = path.sub(%r{\A((\./)|(\.\./))+}, '') # Remove all leading ./ or ../ sequences
          normalized_path.sub(/\.rb\z/, '') # Remove trailing .rb extension
        end
      end
    end
  end
end
