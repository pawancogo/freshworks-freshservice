# frozen_string_literal: true

module Runway
  module FsCops
    # This cop prevents the usage of WebMock.enable! and WebMock.disable! in spec files.
    #
    # WebMock is already configured globally via spec/support/webmock_helper.rb,
    # so manually enabling or disabling it inside individual specs is unnecessary
    # and may cause inconsistent behavior.
    #
    # @example
    #   # bad
    #   before do
    #     WebMock.enable!
    #   end
    #
    #   after do
    #     WebMock.disable!
    #   end
    #
    #   # good
    #   # WebMock is already configured globally
    class PreventWebmockEnableDisable < RuboCop::Cop::Base
      MSG = 'Do not manually enable or disable WebMock in specs. ' \
            'Use with_net_connect_allowed within a spec to allow network access when needed.'

      SPEC_FILE_REGEX = %r{/(spec|integration_spec)/.*_spec\.rb\z}.freeze

      # Matches:
      #   WebMock.enable!
      #   WebMock.disable!
      def_node_matcher :webmock_toggle?, <<~PATTERN
        (send
          (const nil? :WebMock)
          {:enable! :disable!})
      PATTERN

      def on_send(node)
        return unless spec_file?
        puts "webmock_toggle?(node) #{webmock_toggle?(node)}"
        return unless webmock_toggle?(node)

        add_offense(node, message: MSG)
      end

      private

      def spec_file?
        processed_source.file_path.match?(SPEC_FILE_REGEX)
      end
    end
  end
end
