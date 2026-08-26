# frozen_string_literal: true
module DevopsPlatform
  module Assertion
    class PullRequestService < BaseService
      private def entity_type
        :pull_request
      end
    end
  end
end
