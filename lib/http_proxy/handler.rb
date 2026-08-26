# frozen_string_literal: true
# handler_type specific timeouts to be configured in http_proxy.yml

module HttpProxy
  class Handler
    def call
      circuit.run do
        HttpProxy::Client.request(
          method: request_method,
          url: url,
          headers: headers,
          params: params,
          body: body,
          open_timeout: open_timeout,
          read_timeout: read_timeout,
          adapter: adapter,
          flat_params_encoder: flat_params_encoder,
          multipart: multipart)
      end
    end

    def request_method
      :get
    end

    def url; end

    def params
      {}
    end

    def body
      nil
    end

    def handler_type
      raise NotImplementedError, 'Missing Handler Type'
    end

    def headers
      nil
    end

    def adapter
      :typhoeus
    end

    def flat_params_encoder; end

    def multipart; end

    private

    def circuit
      Circuitbox.circuit(handler_type, circuit_config)
    end

    def circuit_config
      CircuitConstants.get_config[handler_type] || CircuitConstants.get_config[:pm]
    end

    # open_timeout can be configured in 3 modes -
    # 1. open_timeout specified as 'attr_reader :open_timeout' in child proxy classes and set in 'initialize' via keyword args.
    # 2. 'handler_type' specific timeouts can be overridden in 'http_proxy.yml'
    # 3. default timeout from 'http_proxy.yml'
    def open_timeout
      proxy_cofigs.dig(handler_type, :open_timeout) || proxy_cofigs[:open_timeout]
    end

    # read_timeout can be configured in 3 modes -
    # 1. read_timeout specified as 'attr_reader :read_timeout' in child proxy classes and set in 'initialize' via keyword args.
    # 2. 'handler_type' specific timeouts can be overridden in 'http_proxy.yml'
    # 3. default timeout from 'http_proxy.yml'

    def read_timeout
      proxy_cofigs.dig(handler_type, :read_timeout) || proxy_cofigs[:read_timeout]
    end

    def proxy_cofigs
      HttpProxy::Constants.get_config
    end
  end
end
