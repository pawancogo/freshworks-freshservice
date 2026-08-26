# frozen_string_literal: true

module Workflow
  module Exceptions
    module Loop
      class InvalidCollectionError < Workflow::Exceptions::Base::UnexpectedError; end
    end
  end
end
