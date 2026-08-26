# frozen_string_literal: true
module Workflow
  module Exceptions
    module Action
      class UnexpectedError < Workflow::Exceptions::Base::UnexpectedError; end
      class TaskCreationError < Workflow::Exceptions::Base::UnexpectedError; end
      class SendEmailException < Workflow::Exceptions::Base::UnexpectedError; end
      class CustomRollback < Workflow::Exceptions::Base::UnexpectedError; end
      class NotFoundError < Workflow::Exceptions::Base::NotFoundError; end
    end
  end
end
