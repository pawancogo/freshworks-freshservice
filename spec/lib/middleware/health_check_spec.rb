# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Middleware::HealthCheck, type: :unit do
  let(:test_app) { lambda { |_| [200, {}, ['OK']] } }
  let(:middleware) { described_class.new(test_app) }

  def env_for(url, opts = {})
    Rack::MockRequest.env_for(url, opts)
  end

  def mock_git_commands
    allow(middleware).to receive(:`).with('git tag --points-at HEAD').and_return('')
    allow(middleware).to receive(:`).with('git branch').and_return('* main')
    allow(middleware).to receive(:`).with('git describe --tags').and_return('v1.0.0-1-g1234567')
    allow(middleware).to receive(:`).with('git rev-parse HEAD').and_return('abc123def456')
  end

  describe '#call' do
    context 'health check endpoint' do
      it 'returns success when restart file does not exist' do
        allow(File).to receive(:exist?).with('/tmp/helpkit_app_restart.txt').and_return(false)

        status, headers, body = middleware.call(env_for('/health_checkup'))

        expect(status).to eq(200)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['Success'])
      end

      it 'returns failure when restart file exists' do
        allow(File).to receive(:exist?).with('/tmp/helpkit_app_restart.txt').and_return(true)

        status, headers, body = middleware.call(env_for('/health_checkup'))

        expect(status).to eq(400)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['Out of traffic'])
      end

      it 'returns success for _health_check path (HAProxy / load balancer)' do
        allow(File).to receive(:exist?).with('/tmp/helpkit_app_restart.txt').and_return(false)

        status, headers, body = middleware.call(env_for('/_health_check'))

        expect(status).to eq(200)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['Success'])
      end

      it 'returns success for /api/health_checkup and /api/_health_check paths' do
        allow(File).to receive(:exist?).with('/tmp/helpkit_app_restart.txt').and_return(false)

        %w[/api/health_checkup /api/_health_check].each do |path|
          status, headers, body = middleware.call(env_for(path))
          expect(status).to eq(200), "expected 200 for #{path}"
          expect(body).to eq(['Success'])
        end
      end
    end

    context 'invalid parameter handling' do
      it 'returns failure when Rack::Utils::InvalidParameterError is raised while parsing query' do
        allow(Rack::Utils).to receive(:parse_query).and_raise(Rack::Utils::InvalidParameterError, 'bad param')

        status, headers, body = middleware.call(env_for('/health_checkup?foo=bar'))

        expect(status).to eq(400)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['Out of traffic'])
      end

      it 'returns failure when ArgumentError with invalid %-encoding is raised while parsing query' do
        allow(Rack::Utils).to receive(:parse_query).and_raise(ArgumentError, 'invalid %-encoding in query')

        status, headers, body = middleware.call(env_for('/health_checkup?foo=%E0'))

        expect(status).to eq(400)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['Out of traffic'])
      end

      it 're-raises ArgumentError when it is not an invalid %-encoding case' do
        allow(Rack::Utils).to receive(:parse_query).and_raise(ArgumentError, 'some other error')

        expect { middleware.call(env_for('/health_checkup?foo=bar')) }.to raise_error(ArgumentError, 'some other error')
      end
    end

    context 'version check endpoint' do
      before { mock_git_commands }

      context 'basic version check (backward compatibility)' do
        it 'returns plain text version when no parameters provided' do
          status, headers, body = middleware.call(env_for('/version_check'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('text/plain')
          expect(body[0]).to eq('main')
        end

        it 'returns git tag when tag points at HEAD' do
          allow(middleware).to receive(:`).with('git tag --points-at HEAD').and_return('v1.0.0')
          allow(middleware).to receive(:`).with('git describe --tags').and_return('v1.0.0-1-g1234567')

          status, headers, body = middleware.call(env_for('/version_check'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('text/plain')
          expect(body[0]).to eq('v1.0.0-1-g1234567')
        end

        it 'strips asterisk and whitespace from git output' do
          allow(middleware).to receive(:`).with('git tag --points-at HEAD').and_return('')
          allow(middleware).to receive(:`).with('git branch').and_return('* main')

          _, _, body = middleware.call(env_for('/version_check'))

          expect(body[0]).to eq('main')
        end
      end

      context 'with verbose parameter' do
        it 'returns JSON with branch and commit when verbose=true' do
          status, headers, body = middleware.call(env_for('/version_check?verbose=true'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('application/json')

          response = JSON.parse(body[0])
          expect(response['itildesk']['branch']).to eq('main')
          expect(response['itildesk']['commit']).to eq('abc123def456')
        end

        it 'returns JSON with tag name when tag is at HEAD and verbose=true' do
          allow(middleware).to receive(:`).with('git tag --points-at HEAD').and_return('v2.0.0')
          allow(middleware).to receive(:`).with('git describe --tags').and_return('v2.0.0')

          status, headers, body = middleware.call(env_for('/version_check?verbose=true'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('application/json')

          response = JSON.parse(body[0])
          expect(response['itildesk']['branch']).to eq('v2.0.0')
          expect(response['itildesk']['commit']).to eq('abc123def456')
        end

        it 'returns JSON with only branch when verbose=false' do
          status, headers, body = middleware.call(env_for('/version_check?verbose=false'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('text/plain')
          expect(body[0]).to eq('main')
        end
      end

      context 'with include parameter' do
        before do
          # Mock Net::HTTP to prevent real HTTP calls
          mock_http = double('Net::HTTP')
          mock_response = double('Net::HTTPResponse')
          mock_request = double('Net::HTTP::Get')

          allow(Net::HTTP).to receive(:new).and_return(mock_http)
          allow(Net::HTTP::Get).to receive(:new).and_return(mock_request)
          allow(mock_request).to receive(:[]=)
          allow(mock_http).to receive(:request).and_return(mock_response)
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return('{"git":{"branch":"journey-main"}}')

          # Mock journeys domain to prevent real domain lookup
          allow(::Journeys::ApiHelper).to receive(:journeys_edge_domain).and_return('test-journeys.com')
        end

        it 'returns JSON when include parameter is provided' do
          status, headers, body = middleware.call(env_for('/version_check?include=journeys'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('application/json')

          response = JSON.parse(body[0])
          expect(response).to have_key('itildesk')
          expect(response).to have_key('journeys')
        end

        it 'handles unknown service in include parameter' do
          status, _, body = middleware.call(env_for('/version_check?include=unknown_service'))

          expect(status).to eq(200)
          response = JSON.parse(body[0])
          expect(response['unknown_service']['error']).to eq('unknown service')
        end

        it 'handles multiple services in include parameter' do
          status, _, body = middleware.call(env_for('/version_check?include=journeys,unknown_service'))

          expect(status).to eq(200)
          response = JSON.parse(body[0])
          expect(response).to have_key('journeys')
          expect(response['unknown_service']['error']).to eq('unknown service')
        end
      end

      context 'journey service integration' do
        let(:mock_response) { double('Net::HTTPResponse') }
        let(:journey_response_body) do
          {
            "git" => {
              "branch" => "journey-main",
              "commit" => {
                "id" => {
                  "full" => "journey123commit456"
                }
              }
            },
            "build" => {
              "number" => "123",
              "tag" => "v2.0.0"
            }
          }.to_json
        end

        before do
          @mock_http = double('Net::HTTP')
          @mock_request = double('Net::HTTP::Get')

          allow(Net::HTTP).to receive(:new).and_return(@mock_http)
          allow(Net::HTTP::Get).to receive(:new).and_return(@mock_request)
          allow(@mock_request).to receive(:[]=)
          allow(@mock_http).to receive(:request).and_return(mock_response)

          # Set a default journeys domain for most tests
          allow(::Journeys::ApiHelper).to receive(:journeys_edge_domain).and_return('journeys-service.com')
        end

        it 'fetches journey version successfully' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)

          status, _, body = middleware.call(env_for('/version_check?include=journeys'))

          expect(status).to eq(200)
          response = JSON.parse(body[0])
          expect(response['journeys']['branch']).to eq('v2.0.0')
        end

        it 'fetches journey version with verbose information' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)

          status, _, body = middleware.call(env_for('/version_check?include=journeys&verbose=true'))

          expect(status).to eq(200)
          response = JSON.parse(body[0])
          expect(response['journeys']['branch']).to eq('journey-main')
          expect(response['journeys']['commit']).to eq('journey123commit456')
          expect(response['journeys']['build']['number']).to eq('123')
          expect(response['journeys']['build']['tag']).to eq('v2.0.0')
        end

        it 'handles journey service HTTP failure' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(false)
          allow(mock_response).to receive(:code).and_return('404')
          allow(mock_response).to receive(:body).and_return('Not Found')

          status, _, body = middleware.call(env_for('/version_check?include=journeys'))

          expect(status).to eq(200)
          response = JSON.parse(body[0])
          expect(response['journeys']['error']).to eq('Failed to fetch journey-service version')
        end

        it 'handles journey service network exception' do
          allow(@mock_http).to receive(:request).and_raise(StandardError.new('Network timeout'))

          status, _, body = middleware.call(env_for('/version_check?include=journeys'))

          expect(status).to eq(200)
          response = JSON.parse(body[0])
          expect(response['journeys']['error']).to eq('journey-service error: Network timeout')
        end

        it 'constructs correct journey service URL from journeys edge domain' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)
          allow(::Journeys::ApiHelper).to receive(:journeys_edge_domain).and_return('example.com:8080')

          env = env_for('/version_check?include=journeys')
          env['rack.url_scheme'] = 'https'

          expect(Net::HTTP).to receive(:new).with('example.com', 8080).and_return(@mock_http)

          expected_url = URI::HTTPS.build(
            host: 'example.com',
            port: 8080,
            path: '/api/_/journeys/version_check'
          )
          expect(Net::HTTP::Get).to receive(:new).with(expected_url).and_return(@mock_request)

          middleware.call(env)
        end

        it 'uses configured journeys domain with default scheme' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)
          allow(::Journeys::ApiHelper).to receive(:journeys_edge_domain).and_return('custom-journeys.example.com')

          env = env_for('/version_check?include=journeys')
          # No scheme specified, should default to http

          expect(Net::HTTP).to receive(:new).with('custom-journeys.example.com', 80).and_return(@mock_http)

          expected_url = URI::HTTP.build(
            host: 'custom-journeys.example.com',
            path: '/api/_/journeys/version_check'
          )
          expect(Net::HTTP::Get).to receive(:new).with(expected_url).and_return(@mock_request)

          middleware.call(env)
        end

        it 'sets x-fw-original-domain header correctly' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)

          env = env_for('/version_check?include=journeys')
          env['HTTP_HOST'] = 'my-custom-domain.com:3000'

          expect(@mock_request).to receive(:[]=).with('x-fw-original-domain', 'my-custom-domain.com:3000')

          middleware.call(env)
        end

        it 'sends nil header when HTTP_HOST is not set' do
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)

          env = env_for('/version_check?include=journeys')
          env.delete('HTTP_HOST')

          expect(@mock_request).to receive(:[]=).with('x-fw-original-domain', nil)

          middleware.call(env)
        end
      end

      context 'combined parameters' do
        let(:mock_response) { double('Net::HTTPResponse') }
        let(:journey_response_body) do
          {
            "git" => {
              "branch" => "journey-main",
              "commit" => {
                "id" => {
                  "full" => "journey123commit456"
                }
              }
            },
            "build" => {
              "number" => "123",
              "tag" => "v2.0.0"
            }
          }.to_json
        end

        before do
          mock_http = double('Net::HTTP')
          mock_request = double('Net::HTTP::Get')

          allow(Net::HTTP).to receive(:new).and_return(mock_http)
          allow(Net::HTTP::Get).to receive(:new).and_return(mock_request)
          allow(mock_request).to receive(:[]=)
          allow(mock_http).to receive(:request).and_return(mock_response)
          allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
          allow(mock_response).to receive(:body).and_return(journey_response_body)

          # Mock journeys domain for combined parameters test
          allow(::Journeys::ApiHelper).to receive(:journeys_edge_domain).and_return('journeys-combined.com')
        end

        it 'handles both verbose and include parameters together' do
          status, headers, body = middleware.call(env_for('/version_check?verbose=true&include=journeys'))

          expect(status).to eq(200)
          expect(headers['Content-Type']).to eq('application/json')

          response = JSON.parse(body[0])

          # Check itildesk verbose info
          expect(response['itildesk']['branch']).to eq('main')
          expect(response['itildesk']['commit']).to eq('abc123def456')

          # Check journeys verbose info
          expect(response['journeys']['branch']).to eq('journey-main')
          expect(response['journeys']['commit']).to eq('journey123commit456')
          expect(response['journeys']['build']['number']).to eq('123')
          expect(response['journeys']['build']['tag']).to eq('v2.0.0')
        end
      end
    end

    context 'version info endpoint' do
      it 'returns version from Redis' do
        allow(BaseRedis).to receive(:get_key).and_return('v1.2.3')

        status, headers, body = middleware.call(env_for('/version_info'))

        expect(status).to eq(200)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['v1.2.3'])
      end

      it 'handles nil version from Redis' do
        allow(BaseRedis).to receive(:get_key).and_return(nil)

        status, headers, body = middleware.call(env_for('/version_info'))

        expect(status).to eq(200)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq([nil])
      end
    end

    context 'react version check endpoint' do
      it 'returns linked react branch from env' do
        ENV['REACT_BRANCH'] = 'test-react'

        status, headers, body = middleware.call(env_for('/react_version_check'))

        expect(status).to eq(200)
        expect(headers['Content-Type']).to eq('text/plain')
        expect(body).to eq(['test-react'])
      end
    end

    context 'non-matching paths' do
      it 'passes through to the next app for unknown paths' do
        expect(test_app).to receive(:call).and_return([404, {}, ['Not Found']])

        status, _, body = middleware.call(env_for('/unknown_path'))

        expect(status).to eq(404)
        expect(body).to eq(['Not Found'])
      end
    end
  end

  describe '#build_extended_version' do
    before { mock_git_commands }

    it 'builds extended version info for itildesk' do
      result = middleware.build_extended_version([], false, {})

      expect(result[:itildesk][:branch]).to eq('main')
      expect(result[:itildesk]).not_to have_key(:commit)
    end

    it 'includes commit info when verbose is true' do
      result = middleware.build_extended_version([], true, {})

      expect(result[:itildesk][:branch]).to eq('main')
      expect(result[:itildesk][:commit]).to eq('abc123def456')
    end
  end

  describe '#fetch_local_version' do
    before { mock_git_commands }

    it 'returns only branch when verbose is false' do
      result = middleware.fetch_local_version(false)

      expect(result[:branch]).to eq('main')
      expect(result).not_to have_key(:commit)
    end

    it 'returns branch and commit when verbose is true' do
      result = middleware.fetch_local_version(true)

      expect(result[:branch]).to eq('main')
      expect(result[:commit]).to eq('abc123def456')
    end

    it 'returns tag name when tag is at HEAD' do
      allow(middleware).to receive(:`).with('git tag --points-at HEAD').and_return('v2.1.0')
      allow(middleware).to receive(:`).with('git describe --tags').and_return('v2.1.0')

      result = middleware.fetch_local_version(false)

      expect(result[:branch]).to eq('v2.1.0')
      expect(result).not_to have_key(:commit)
    end

    it 'returns tag name and commit when tag is at HEAD and verbose is true' do
      allow(middleware).to receive(:`).with('git tag --points-at HEAD').and_return('v2.1.0')
      allow(middleware).to receive(:`).with('git describe --tags').and_return('v2.1.0')

      result = middleware.fetch_local_version(true)

      expect(result[:branch]).to eq('v2.1.0')
      expect(result[:commit]).to eq('abc123def456')
    end
  end

  describe '#fetch_journey_version' do
    let(:env) { { 'rack.url_scheme' => 'https', 'HTTP_HOST' => 'example.com' } }
    let(:mock_response) { double('Net::HTTPResponse') }
    let(:journey_response_body) do
      {
        "git" => {
          "branch" => "journey-main",
          "commit" => {
            "id" => {
              "full" => "journey123commit456"
            }
          }
        },
        "build" => {
          "number" => "123",
          "tag" => "v2.0.0"
        }
      }.to_json
    end

    before do
      @mock_http_fetch = double('Net::HTTP')
      @mock_request_fetch = double('Net::HTTP::Get')

      allow(Net::HTTP).to receive(:new).and_return(@mock_http_fetch)
      allow(Net::HTTP::Get).to receive(:new).and_return(@mock_request_fetch)
      allow(@mock_request_fetch).to receive(:[]=)
      allow(@mock_http_fetch).to receive(:request).and_return(mock_response)

      # Mock journeys domain for fetch tests
      allow(::Journeys::ApiHelper).to receive(:journeys_edge_domain).and_return('fetch-test-journeys.com')
    end

    it 'returns build tag in branch key when verbose is false and build tag is present' do
      allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow(mock_response).to receive(:body).and_return(journey_response_body)

      result = middleware.fetch_journey_version(false, env)

      expect(result[:branch]).to eq('v2.0.0')
      expect(result).not_to have_key(:commit)
      expect(result).not_to have_key(:build)
    end

    it 'falls back to git branch when verbose is false and build tag is absent' do
      body_without_tag = {
        "git" => {
          "branch" => "journey-main",
          "commit" => { "id" => { "full" => "journey123commit456" } }
        }
      }.to_json

      allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow(mock_response).to receive(:body).and_return(body_without_tag)

      result = middleware.fetch_journey_version(false, env)

      expect(result[:branch]).to eq('journey-main')
    end

    it 'uses build tag when verbose is false and git branch is missing' do
      body_tag_only = { "build" => { "tag" => "production_04_05_2026_journeys" } }.to_json

      allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow(mock_response).to receive(:body).and_return(body_tag_only)

      result = middleware.fetch_journey_version(false, env)

      expect(result[:branch]).to eq('production_04_05_2026_journeys')
    end

    it 'returns full info when verbose is true' do
      allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow(mock_response).to receive(:body).and_return(journey_response_body)

      result = middleware.fetch_journey_version(true, env)

      expect(result[:branch]).to eq('journey-main')
      expect(result[:commit]).to eq('journey123commit456')
      expect(result[:build][:number]).to eq('123')
      expect(result[:build][:tag]).to eq('v2.0.0')
    end

    it 'handles missing git branch in response' do
      allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow(mock_response).to receive(:body).and_return('{}')

      result = middleware.fetch_journey_version(false, env)

      expect(result[:branch]).to be_nil
    end

    it 'handles malformed JSON response' do
      allow(mock_response).to receive(:is_a?).with(Net::HTTPSuccess).and_return(true)
      allow(mock_response).to receive(:body).and_return('invalid json')

      result = middleware.fetch_journey_version(false, env)

      expect(result[:error]).to match(/journey-service error:/)
    end
  end
end
