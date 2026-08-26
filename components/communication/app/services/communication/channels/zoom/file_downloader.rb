# frozen_string_literal: true

module Communication
  module Channels
    module Zoom
      class FileDownloader
        include ZoomConstants

        def initialize(logger_context = {})
          @logger_context = logger_context
        end

        def download(url, redirect_count = 0)
          return nil if redirect_limit_exceeded?(redirect_count)

          response = perform_http_request(url)
          handle_http_response(response, redirect_count)
        rescue => e
          log_error('Error downloading file from URL', error: e.message)
          nil
        end

        private

        attr_reader :logger_context

        def redirect_limit_exceeded?(redirect_count)
          max_redirects = MAX_HTTP_REDIRECTS
          if redirect_count >= max_redirects
            log_error("Too many redirects (#{redirect_count}) for URL")
            return true
          end
          false
        end

        def perform_http_request(url)
          uri = URI.parse(url)
          http = setup_http_client(uri)
          request = Net::HTTP::Get.new(uri.request_uri)
          http.start { |http| http.request(request) }
        end

        def setup_http_client(uri)
          http = Net::HTTP.new(uri.host, uri.port)
          http.use_ssl = uri.scheme == 'https'
          http.read_timeout = Import::Constants::SNOW_IMPORT_READ_TIME_OUT
          http.open_timeout = Import::Constants::SNOW_IMPORT_OPEN_TIME_OUT
          http
        end

        def handle_http_response(response, redirect_count)
          case response
          when Net::HTTPSuccess
            log_info("Successfully downloaded file, size: #{response.body.bytesize} bytes")
            response.body
          when Net::HTTPRedirection
            handle_redirect(response, redirect_count)
          else
            log_http_error(response)
            nil
          end
        end

        def handle_redirect(response, redirect_count)
          log_info('Redirect received, following')
          redirect_url = response['location']
          download(redirect_url, redirect_count + 1)
        end

        def log_http_error(response)
          log_error("Failed to download file - HTTP #{response.code}: #{response.message}")
        end

        def log_info(message)
          context_string = build_context_string
          Rails.logger.info("[FileDownloader] #{message}#{context_string}")
        end

        def log_error(message, error: nil)
          context_string = build_context_string
          full_message = error ? "#{message}, error: #{error}" : message
          Rails.logger.error("[FileDownloader] #{full_message}#{context_string}")
        end

        def build_context_string
          return '' if logger_context.empty?

          parts = []
          parts << "account_id: #{logger_context[:account_id]}" if logger_context[:account_id]
          parts << "ticket_id: #{logger_context[:ticket_id]}" if logger_context[:ticket_id]
          parts << "meeting_id: #{logger_context[:meeting_id]}" if logger_context[:meeting_id]
          parts << "communication_id: #{logger_context[:communication_id]}" if logger_context[:communication_id]

          parts.any? ? " - #{parts.join(', ')}" : ''
        end
      end
    end
  end
end
