# frozen_string_literal: true
module Software
  module FreshorchestratorErrors
    class UnexpectedException < StandardError
    end
    class ServiceUnavailableException < StandardError
    end
  end
end
