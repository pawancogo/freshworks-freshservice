# frozen_string_literal: true
module Workflow
  module Exceptions
    module Common
      class UnexpectedError < Workflow::Exceptions::Base::BaseError; end
      class JidException < Workflow::Exceptions::Base::BaseError; end
      class S3ReadException < Workflow::Exceptions::Base::BaseError; end
      class S3WriteException < Workflow::Exceptions::Base::BaseError; end
      class S3DeleteException < Workflow::Exceptions::Base::BaseError; end
      class ElasticSearchException < Workflow::Exceptions::Base::BaseError; end
      class RecordNotFound < Workflow::Exceptions::Base::BaseError; end
      class CustomRollback < Workflow::Exceptions::Base::BaseError; end
      class InvalidConfiguration < Workflow::Exceptions::Base::BadRequestError; end
      class LiquidError < Workflow::Exceptions::Base::BaseError; end
    end
  end
end
