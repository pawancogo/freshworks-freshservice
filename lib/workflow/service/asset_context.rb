# frozen_string_literal: true

module Workflow
  module Service
    class AssetContext < IterationContextBase
      def initialize(attrs = {}, key = nil)
        super(attrs, key)
      end
    end
  end
end
