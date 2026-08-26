# frozen_string_literal: true

module Rack
  class Request
    # Patch for
    # [CVE-2020-8184] Percent-encoded cookies can be used to overwrite existing prefixed cookie names
    def cookies
      hash = @env['rack.request.cookie_hash'] ||= {}
      string = @env['HTTP_COOKIE']

      return hash if string == @env['rack.request.cookie_string']
      hash.clear

      # According to RFC 2109:
      #   If multiple cookies satisfy the criteria above, they are ordered in
      #   the Cookie header such that those with more specific Path attributes
      #   precede those with less specific.  Ordering with respect to other
      #   attributes (e.g., Domain) is unspecified.
      cookies = string.split(/[;,] */n).each_with_object({}) do |cookie, cookies|
        next if cookie.empty?
        key, value = cookie.split('=', 2)
        cookies[key] = (Rack::Utils.unescape(value) rescue value) unless cookies.key?(key)
      end
      cookies.each { |k, v| hash[k] = (Array === v) ? v.first : v }
      @env['rack.request.cookie_string'] = string
      hash
    end
  end
end
