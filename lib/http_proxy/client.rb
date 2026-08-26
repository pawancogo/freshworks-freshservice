# frozen_string_literal: true
# Http Calls made using Faraday with default adapter typhoeus
require 'typhoeus'
require 'typhoeus/adapters/faraday'

module HttpProxy
  class Client
    class << self
      # https://github.com/yammer/circuitbox/issues/171#issuecomment-860969171
      # Please do not utilize parallel requests in faraday, encapsulated in circuitbox.
      # There exist an issue when running parallel requests via faraday's methods returning lambda's that get executed later.
      # This means the circuit "finishes" executing before any request happens.
      def request(method:, url:, headers: {}, params: {}, body: nil, adapter:, open_timeout:, read_timeout:, flat_params_encoder: false, multipart: false)
        client(adapter, flat_params_encoder: flat_params_encoder, multipart: multipart).public_send(method) do |req|
          req.url(url)
          req.headers = headers
          req.options.timeout = read_timeout
          req.options.open_timeout = open_timeout
          req.params = params
          req.body = body
        end
      end

      private

      def get_variable_name(flat_params_encoder: false, multipart: false)
        instance_variable_name = ['@_fs_']
        instance_variable_name << 'flat_' if flat_params_encoder
        instance_variable_name << 'multipart_' if multipart
        instance_variable_name << 'http_client'

        instance_variable_name.join.to_sym
      end

      def client(adapter, flat_params_encoder: false, multipart: false)
        instance_variable = get_variable_name(flat_params_encoder: flat_params_encoder, multipart: multipart)
        instance_variable_get(instance_variable) || instance_variable_set(instance_variable, Faraday.new(ssl: ssl_options) do |connection|
          connection.use :instrumentation
          if multipart
            connection.request :multipart
            connection.request :url_encoded
          else
            connection.request :json
          end
          connection.response :json, content_type: /\bjson$/
          connection.adapter adapter
          connection.options.params_encoder = Faraday::FlatParamsEncoder if flat_params_encoder
        end)
      end

      def ssl_options
        # Disable SSL verification in test environment to allow WebMock to intercept
        # Typhoeus requests. After Typhoeus 1.5.0 upgrade, SSL verification happens
        # before WebMock can intercept, causing "SSL peer certificate" errors in tests.
        if Rails.env.test?
          { verify: false }
        else
          {}
        end
      end
    end
  end
end
