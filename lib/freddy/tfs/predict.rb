# frozen_string_literal: true

module Freddy
  module Tfs
    class Predict
      def initialize(ticket:, account: Account.current)
        @ticket = ticket
        @account = account
      end

      def call
        response = make_request
        Rails.logger.info("Freddy::Tfs::Predict API response: status=#{response.code} body=#{response.body}")
        PredictionParser.new(ticket: @ticket, predictions: extract_predictions(response), account: @account).call
      rescue StandardError => e
        Rails.logger.error("Freddy::Tfs::Predict API error: #{e.class} – #{e.message}")
        {}
      end

      private

      def make_request
        ServiceHelpers::ServiceClient.new(headers, body.to_json, :post, url, :ml_tfs).make_request
      end

      def extract_predictions(raw)
        data = raw.is_a?(Hash) ? raw : JSON.parse(raw.body)
        Array(data['predictions'])
      end

      def url
        "#{MlServiceConfig[:ml_tfs][:predict_api_v2_base]}/#{@ticket.id}/field-suggestions"
      end

      def headers
        {
          'Content-Type' => MlServiceConfig[:ml_tfs][:content_type],
          'authorization' => "Bearer #{jwt_token}",
          'account-id' => @account.id.to_s,
          'product' => Freddy::CopilotConstants::FRESHSERVICE
        }
      end

      def body
        {
          subject: @ticket.subject.to_s,
          description: @ticket.description.to_s,
          display_id: @ticket.display_id.to_s,
          source: @ticket.source_name.to_s
        }
      end

      def jwt_token
        JWT.encode(
          { iss: AppConfig[:app_name].downcase, iat: Time.current.to_i, exp: (Time.current + 10.minutes).to_i },
          MlServiceConfig[:freddy_advice][:secret],
          'HS256'
        )
      end
    end
  end
end
