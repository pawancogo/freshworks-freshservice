# frozen_string_literal: true
module Workflow
  module Exceptions
    module Node
      class UnexpectedError < Workflow::Exceptions::Base::UnexpectedError; end
      class NodeCreationError < Workflow::Exceptions::Base::UnexpectedError; end
      class NodeDeletionError < Workflow::Exceptions::Base::UnexpectedError; end
    end
  end
end
