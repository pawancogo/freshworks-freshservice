# frozen_string_literal: true
module Middleware
  class BadMultipartFormDataSanitizer
    def initialize(app)
      @app = app
    end

    # Added this middleware to handle the EOF error raised where invalid boundary is passed for the multipart data
    # This is fixed in rack 3.*
    # we can remove this when we are upgrading the rack to 3.*
    def call(env)
      if env['CONTENT_TYPE']&.include?("multipart/form-data")
        begin
          Rack::Multipart.parse_multipart(env)
        rescue EOFError
          # set content-type to multipart/form-data without the boundary part
          # to handle the case where empty content is submitted
          env['CONTENT_TYPE'] = 'multipart/form-data'
        end
      end

      @app.call(env)
    end
  end
end
