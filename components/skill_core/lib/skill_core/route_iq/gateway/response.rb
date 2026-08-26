# frozen_string_literal: true
module SkillCore
  module RouteIq
    module Gateway
      class Response
        attr_reader :status, :body, :error

        def initialize(status:, body:, error: nil)
          @status = status
          @body = body
          @error = error
        end

        def success?
          status.between?(200, 299)
        end

        def client_error?
          status.between?(400, 499)
        end

        def server_error?
          status >= 500
        end
      end
    end
  end
end
