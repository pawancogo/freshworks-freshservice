# frozen_string_literal: true
# keys on which haystack is putting filter on , and the json filter format expected from fe: https://confluence.freshworks.com/pages/viewpage.action?pageId=369563365
# api reference: https://confluence.freshworks.com/display/HAYS/Docker+compose+for+development+environment+-+User+facing+logs

module Admin
  class DebugLogsService < ApplicationService
    attr_reader :params

    def initialize(params:)
      params.extract!(*(DebugLogsConstants::DEFAULT_INDEX_FIELDS))
      @params = params.symbolize_keys.transform_keys!(&DebugLogsConstants::FILTER_MAP)
    end

    def call
      api_response
    end

    private

    def api_response
      response = HaystackUflProxy.new(body: haystack_request_body).call
      raise "Haystack failed with response: #{response.to_hash.except(:request_headers)} & params: #{params}" unless response.success?
      # haystack cursor range is in JAVA long which is bigger than JS range, so we are converting it into string
      response.body.tap do |body|
        body['cursor'] = body['cursor'].map(&:to_s)
        body['results'].each do |result|
          result.except!(*DebugLogsConstants::UNUSED_HAYSTACK_KEYS)
        end
      end
    end

    def haystack_request_body
      # haystack needs iso8601, with "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'" format, iso8601(N)->N sets the offset
      {
        start_time: (Time.zone.now.utc - 31.days).iso8601(3),
        end_time: (Time.zone.now.utc + 1.minute).iso8601(3),
        per_page: DebugLogsConstants::PER_PAGE,
        cursor: JSON.parse(params[:cursor])&.map(&:to_i),
        sort_direction: params[:sort_direction] || 'desc',
        freshquery: construct_freshquery
      }
    end

    def construct_freshquery
      # "freshquery format": "account_id:'9501403' AND 'aws 5' AND payload.model_properties.name:'aws 5'"
      freshquery = "account_id: '#{current_account.id}'"
      params.each do |key, value|
        # cursor, sort_direction are seprate keys in haystack body, and search is only a plain sting without any key
        next if key == :cursor || key == :sort_direction || value.nil?
        (key == :search) ? freshquery += " AND '#{value}'" : freshquery += " AND #{key}: '#{value}'"
      end
      freshquery
    end

  end
end
