# frozen_string_literal: true
module RuboCop
  module Cop
    # This cop ensures that each RSpec spec file includes a `type:` metadata tag
    # (e.g., `type: :model`, `type: :controller`, `type: :unit`, etc.) in the top-level
    # `describe` block. This metadata is used to filter and organize specs appropriately.
    # Common spec types include:
    #   - `:model`      — tests for ActiveRecord models and their validations or associations
    #   - `:controller` — tests for Rails controllers and their actions
    #   - `:helper`     — tests for view helper modules
    #   - `:job`        — tests for background jobs and ActiveJob classes
    #   - `:mailer`     — tests for ActionMailer mailers and email generation
    #   - `:routing`    — tests for Rails routing configuration
    #   - `:view`       — tests for view templates rendering
    #   - `:worker`     — tests for background workers (e.g., Sidekiq, Resque)
    #   - `:unit`       — tests for plain Ruby objects (POROs), without relying on Rails, DB, or external services.
    #   - `:config`     - tests for configuration-related behavior, such as Rubocop configuration
    #   - `:request`    — integration tests for API endpoints or full HTTP requests
    #   - `:feature`    — end-to-end acceptance tests, often with Capybara for simulating user interaction
    #   - `:system`     — system tests for browser-driven scenarios
    #
    #
    # Examples:
    #
    #   # bad
    #     RSpec.describe MyWorker do
    #       # spec examples
    #     end
    #
    #   # good
    #     RSpec.describe MyWorker, type: :worker do
    #       # spec examples
    #     end
    #
    class MandateTypeMetadataInRspec < Base
      NON_UNIT_SPEC_FILE_REGEX = %r{.*/spec/.*_spec\.rb\z}.freeze
      MANDATE_TYPE_METADATA_MSG = "Spec file must include a `type:` metadata (e.g., type: :model, type: :worker, type: :unit)
        to specify the kind of spec it contains. This metadata helps categorize specs—such as :model,
        :controller, :worker, :unit, :feature, :request, :system, :mailer, :helper, :routing, and :view—
        and enables efficient filtering and running of specific test types."

      def on_new_investigation
        return unless non_unit_spec_file?

        describe_node = rspec_describe_node
        return unless rspec_describe_node

        add_offense(describe_node, message: MANDATE_TYPE_METADATA_MSG) unless type_metadata?(describe_node)
      end

      private

      def rspec_describe_node
        processed_source.ast&.each_node(:send)&.find { |node| node.method?(:describe) }
      end

      def type_metadata?(describe_node)
        describe_node.arguments.any? do |arg|
          arg.hash_type? && arg.pairs.any? { |pair| pair.key.value == :type }
        end
      end

      def non_unit_spec_file?
        # matches any file path that is located under a `spec/` directory (at any depth) and ends with `_spec.rb`
        processed_source.file_path.match?(NON_UNIT_SPEC_FILE_REGEX)
      end
    end
  end
end
