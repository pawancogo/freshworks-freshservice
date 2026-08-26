# frozen_string_literal: true
module RuboCop
  module Cop
    module UnitSpec
      # This cop ensures that unit spec files include `type: :unit`
      # metadata in their top-level `describe` block.
      #
      # Examples:
      #   # bad
      #     RSpec.describe MyClass do
      #       # ...
      #     end
      #
      #   # good
      #     RSpec.describe MyClass, type: :unit do
      #       # ...
      #     end
      #
      class MandateUnitTag < Base
        UNIT_SPEC_FILE_REGEX = %r{\A(unit/.*_spec\.rb|components/[^/]+/unit/.*_spec\.rb)\z}.freeze
        MANDATE_UNIT_TAG_MSG = 'Unit spec file must include `type: :unit` metadata to indicate that it is a unit spec.'

        def on_new_investigation
          return unless unit_spec_file?

          node = rspec_describe_node
          return unless node

          add_offense(node, message: MANDATE_UNIT_TAG_MSG) unless unit_type_metadata?(node)
        end

        private

        def rspec_describe_node
          processed_source.ast&.each_node(:send)&.find { |node| node.method?(:describe) }
        end

        def unit_type_metadata?(describe_node)
          describe_node.arguments.any? do |arg|
            next unless arg.hash_type?

            arg.pairs.any? do |pair|
              pair.key.value == :type && pair.value.value == :unit
            end
          end
        end

        def unit_spec_file?
          # Only files under 'unit/**/*_spec.rb' and 'components/*/unit/**/*_spec.rb' are matched.
          # Update this regex if you need to allow additional directory structures or patterns.
          relative_file_path.match?(UNIT_SPEC_FILE_REGEX)
        end

        def relative_file_path
          Pathname.new(processed_source.file_path).relative_path_from(Pathname.pwd).to_s
        end
      end
    end
  end
end
