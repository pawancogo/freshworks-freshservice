# frozen_string_literal: true

# Disable SSL verification for Typhoeus requests in test environment.
#
# After Typhoeus 1.5.0 upgrade, SSL verification happens before WebMock can
# intercept requests, causing "SSL peer certificate or SSH remote key was not OK"
# errors in tests. This configuration intercepts all Typhoeus requests and
# disables SSL verification to allow WebMock stubbing to work correctly.
#
# This applies to:
# - Direct Typhoeus::Request calls (used by SearchService, JourneyService, etc.)
# - Faraday with Typhoeus adapter (used by HttpProxy::Client)
#
# Reference: https://github.com/typhoeus/typhoeus#request-options

require 'typhoeus'

Typhoeus::Config.verbose = false

# Only register the callback once to avoid duplicate processing
unless defined?(TYPHOEUS_SSL_DISABLED)
  TYPHOEUS_SSL_DISABLED = true

  # Register a before callback that modifies all requests to disable SSL verification
  Typhoeus.before do |request|
    # Disable SSL peer verification - don't verify the SSL certificate is valid
    request.options[:ssl_verifypeer] = false
    # Disable SSL host verification - don't verify the hostname matches the certificate
    request.options[:ssl_verifyhost] = 0
  end
end
