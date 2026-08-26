# frozen_string_literal: true
module Workflow
  module Exceptions
    module Event
      class UnexpectedError < Workflow::Exceptions::Base::UnexpectedError; end
      class EventCreationError < Workflow::Exceptions::Base::UnexpectedError; end
      class EventDeletionError < Workflow::Exceptions::Base::UnexpectedError; end
    end
  end
end
