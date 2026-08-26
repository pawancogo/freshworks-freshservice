# frozen_string_literal: true
module ActivitiesLog
  module Transformers
    class ImportLogTransformer < ActivityTransformer
      include DateTimeFormatter

      def transform
        # Rails.logger.info " ---Input data : #{@response[:links]}, #{@response["links"]}, #{@response["links"][0]["href"]}, #{extract_start_token(@response["links"][0]["href"])}"
        # start_token = @response[:links].blank? ? "" : parse_start_token(@response[:links][0][:href])
        start_token = @response['links'].blank? ? '' : extract_start_token(@response['links'][0]['href'])
        @response = @response['data']
        parsed_import_activities = []
        @response.each do |import_activity|
          result = {}
          import_activity.deep_symbolize_keys!
          result[:created_at] = formated_date(Time.zone.at(import_activity[:timestamp] / 1000.0), { include_year: true})
          result[:content] = import_activity[:object][:message]
          parsed_import_activities << result
        end
        if parsed_import_activities.present? && @response.present?
          parsed_import_activities.last[:before_time] = @params_obj[:before]
          parsed_import_activities.last[:start_token] = start_token
        end
        parsed_import_activities
      end

      # def parse_start_token(url)
      #   uri = URI.parse url
      #   params = Hash[URI.decode_www_form uri.query]
      #   params["start_token"].to_i
      # end
    end
  end
end
