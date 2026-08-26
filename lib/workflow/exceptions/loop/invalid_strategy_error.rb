# frozen_string_literal: true

module Workflow
  module Exceptions
    module Loop
      class InvalidStrategyError < Workflow::Exceptions::Base::UnexpectedError; end
    end
  end
end
