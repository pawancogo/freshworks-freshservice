# frozen_string_literal: true
module ErrorAlerts
  class WorkatoErrorParser
    attr_accessor :payload

    PATTERNS = {
      account_id: /FS Tenant (\d+)/,
      recipe_id: %r{recipes/(\d+)},
      recipe_name: %r{Recipe.*?</h4>.*?<a[^>]*>(.*?)</a>}m,
      error_message: %r{Error summary.*?</h4>.*?<p[^>]*>(.*?)</p>}m,
      job_id: %r{job/j-([A-Za-z0-9_-]+)},
      folder_name: %r{Folder.*?</h4>.*?<p[^>]*>Home/([^<\s]+)}m
    }

    def initialize(payload)
      @payload = payload
    end

    def parse
      result = {}
      PATTERNS.each do |key, pattern|
        result[key] = extract_pattern(pattern)&.strip
      end

      result
    end

    private

    def extract_pattern(pattern)
      match = payload.match(pattern)
      match ? match[1] : nil
    end
  end
end
