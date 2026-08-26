# frozen_string_literal: true
module Workflow
  module Exceptions
    module Reader
      class BadRequestError < Workflow::Exceptions::Base::BadRequestError; end
      class UnauthorizedError < Workflow::Exceptions::Base::UnauthorizedError; end
      class ForbiddenError < Workflow::Exceptions::Base::ForbiddenError; end
      class NotFoundError < Workflow::Exceptions::Base::NotFoundError; end
      class TemporaryServerError < Workflow::Exceptions::Base::TemporaryServerError; end
      class RateLimitError < Workflow::Exceptions::Base::RateLimitError; end
      class UnexpectedError < Workflow::Exceptions::Base::UnexpectedError; end
      class ConnectionError < Workflow::Exceptions::Base::ConnectionError; end
      class TimeoutError < Workflow::Exceptions::Base::TimeoutError; end
      class InvalidConfiguration < Workflow::Exceptions::Base::BadRequestError; end
    end
  end
end
