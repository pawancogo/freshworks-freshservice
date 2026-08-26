# frozen_string_literal: true

module CustomActionDispatch
  module Integration
    module RequestHelpers
      extend ActiveSupport::Concern

      included do
        let(:default_headers) { {} }

        %w[get post patch put head delete].each do |method|
          define_method(method) do |path, args = {}|
            args ||= {}
            args = args.with_indifferent_access
            params = args[:params]
            session = args[:session]
            flash = args[:flash]
            headers_or_env = headers = args[:headers]
            body = args[:body]
            as = args[:as] ? args[:as] : args[:format]
            super(path, params: params, format: args[:format], body: body, flash: flash, as: as)
          end
        end

        def xml_http_request(request_method, action, parameters = nil, session = nil, flash = nil)
          @request.env['HTTP_X_REQUESTED_WITH'] = 'XMLHttpRequest'
          @request.env['HTTP_ACCEPT'] ||=  [Mime[:js], Mime[:html], Mime[:xml], 'text/xml', Mime::ALL].join(', ')
          fmt = parameters.delete(:format) unless parameters.nil?
          __send__(request_method, action, { params: parameters, format: fmt, session: session, flash: flash }).tap do
            @request.env.delete 'HTTP_X_REQUESTED_WITH'
            @request.env.delete 'HTTP_ACCEPT'
          end
        end
        alias xhr :xml_http_request
      end
    end
  end
end