# frozen_string_literal: true

module Runway
  module FsCops
    class PreventGlobalRouteDrawing < RuboCop::Cop::Base
      MSG = 'Do not use global route drawing (`%<source>s`) in specs. Use `fake_routes` helper instead.'
      SPEC_FILE_REGEX = /.*_spec\.rb\z/.freeze

      def_node_matcher :global_route_draw?, <<~PATTERN
        (send
          {
            (send (const (const nil? :Helpkit) :Application) :routes)
            (send (send (const nil? :Rails) :application) :routes)
            (ivar :@routes)
          }
          :draw
          ...
        )
      PATTERN

      def on_send(node)
        return unless spec_file?
        return unless global_route_draw?(node)

        add_offense(node, message: format(MSG, source: node.source.lines.first.strip))
      end

      private

      def spec_file?
        processed_source.file_path.match?(SPEC_FILE_REGEX)
      end
    end
  end
end
