# frozen_string_literal: true

# depends on itom_oncall ruby SDK
module Ocs
  module ClientPatch
    def call
      circuit.run do
        super
      end
    end

    private

    def circuit
      Circuitbox.circuit(:oncall, CircuitConstants.get_config[:pm])
    end

    # use this method to add/manipulate headers
    def default_headers
      super.tap do |hsh|
        hsh['X-Request-Id'] = Thread.current[:message_uuid]
        hsh['X-Forwarded-For'] = Thread.current[:client_ip]
        hsh['X-FS-USER-ID'] = User.current&.id
      end
    end
  end
end

Oncall::Client.prepend(Ocs::ClientPatch)
