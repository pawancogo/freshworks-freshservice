# frozen_string_literal: true

module Middleware
  class HealthCheck
    HEALTH_CHECK_PATH = "/health_checkup"
    HEALTH_CHECK_PATH_ALT = "/_health_check"  # used by HAProxy / load balancers
    HEALTH_CHECK_PATHS = [HEALTH_CHECK_PATH, HEALTH_CHECK_PATH_ALT, "/api/health_checkup", "/api/_health_check"].freeze
    VERSION_CHECK_PATH = "/version_check"
    REACT_VERSION_CHECK_PATH = "/react_version_check"
    VERSION_INFO_PATH = "/version_info"
    SUCCESS_RESPONSE = [200, {'Content-Type' => 'text/plain'}, ["Success"]]
    FAILURE_RESPONSE = [400, {'Content-Type' => 'text/plain'}, ["Out of traffic"]]
  
    def initialize(app)
      @app = app
    end

    def call(env)
      path = env['PATH_INFO']
      begin
        query_string = Rack::Utils.parse_query(env['QUERY_STRING'])
      rescue Rack::Utils::InvalidParameterError, ArgumentError => error
        if error.is_a?(Rack::Utils::InvalidParameterError) ||
           (error.is_a?(ArgumentError) && error.message.include?("invalid %-encoding"))
          Rails.logger.error(
            "API Invalid params error: #{env['rack.input'].read}\n" \
            "#{error.message}\n#{error.backtrace.join("\n")}"
          )
          return FAILURE_RESPONSE
        else
          raise error
        end
      end
      include_services = query_string['include']&.split(',') || []
      verbose = query_string['verbose'] == 'true'

      case path
      when *HEALTH_CHECK_PATHS
        File.exist?('/tmp/helpkit_app_restart.txt') ? FAILURE_RESPONSE : SUCCESS_RESPONSE

      when REACT_VERSION_CHECK_PATH
        [200, {'Content-Type' => 'text/plain'}, [ENV['REACT_BRANCH']]]

      when VERSION_CHECK_PATH
        if include_services.any? || verbose
          json_response = build_extended_version(include_services, verbose, env)
          [200, { 'Content-Type' => 'application/json' }, [json_response.to_json]]
        else
          # Maintain original string output for SRE/monitoring
          version = `git tag --points-at HEAD`.present? ? `git describe --tags` : `git branch`
          [200, { 'Content-Type' => 'text/plain' }, [version.delete("*").strip]]
        end

      when VERSION_INFO_PATH
        version = BaseRedis.get_key(Itil::RedisKeys::SOFTWARE_VERSION)
        [200, {'Content-Type' => 'text/plain'}, [version]]

      else
        @app.call(env)
      end
    end

    def build_extended_version(include_services, verbose, env)
      result = {}
      result[:itildesk] = fetch_local_version(verbose)

      include_services.each do |service|
        case service
        when 'journeys'
          result[:journeys] = fetch_journey_version(verbose, env)
        else
          result[service.to_sym] = { error: 'unknown service' }
        end
      end

      result
    end

    def fetch_local_version(verbose)
      # Use same logic as normal case: check for tag first, then branch
      version = `git tag --points-at HEAD`.present? ? `git describe --tags` : `git branch`
      branch_name = version.delete("*").strip

      if verbose
        {
          branch: branch_name,
          commit: `git rev-parse HEAD`.strip
        }
      else
        {
          branch: branch_name
        }
      end
    end

    def fetch_journey_version(verbose, env)
      scheme = env['rack.url_scheme'] || 'http'
      host = ::Journeys::ApiHelper.journeys_edge_domain
      url = URI("#{scheme}://#{host}/api/_/journeys/version_check")

      # Create HTTP request with custom header
      http = Net::HTTP.new(url.host, url.port)
      request = Net::HTTP::Get.new(url)
      request['x-fw-original-domain'] = env['HTTP_HOST']

      res = http.request(request)

      if res.is_a?(Net::HTTPSuccess)
        body = JSON.parse(res.body)

        branch = body.dig("git", "branch")
        build_tag = body.dig("build", "tag")
        # Match itildesk non-verbose behavior: prefer deploy/build tag, else git branch
        version_label = build_tag.presence || branch

        return { branch: version_label } unless verbose

        {
          branch: branch,
          commit: body.dig("git", "commit", "id", "full"),
          build: {
            number: body.dig("build", "number"),
            tag: build_tag
          }
        }
      else
        Rails.logger.warn({ message: "Journey version check returned non-success response", url: url.to_s,
                            status: res.code, body: res.body})
        { error: "Failed to fetch journey-service version" }
      end
    rescue => e
      Rails.logger.error({ message: "Journey version check failed", url: url.to_s, error: e.message })
      { error: "journey-service error: #{e.message}" }
    end
  end
end
