# frozen_string_literal: true

module Workflow
  module Service
    class ReaderContext < IterationContextBase
      def initialize(attrs = {}, key)
        super(attrs, key)
      end
    end
  end
end
