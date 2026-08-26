# frozen_string_literal: true
module JourneyService
  class Client
    attr_reader :uuid, :account_id

    def initialize
      @uuid = RequestStore.store[:message_uuid] || UUIDTools::UUID.timestamp_create.hexdigest
      set_current_user if User.current.blank?
    end

    def journeys(request_params = {}, additional_log_info = {})
      JourneyService::Request.new(journey_path, :get, uuid, request_headers, request_params, additional_log_info).response.data
    end

    def sandbox_journeys(endpoint, body = {}, additional_log_info = {})
      JourneyService::Request.new(endpoint, :post, uuid, request_headers, nil, additional_log_info, body).response.data
    end

    def activities(request_params = {}, additional_log_info = {})
      journey_id = request_params["journey_id"]
      JourneyService::Request.new(activity_path(journey_id), :get, uuid, request_headers, request_params.except("journey_id"), additional_log_info).response.data
    end

    def placeholders(request_params = {}, additional_log_info = {})
      journey_id = request_params["journey_id"]
      JourneyService::Request.new(placeholder_path(journey_id), :get, uuid, request_headers, request_params.except("journey_id"), additional_log_info).response.data
    end

    def associated_journey(request_params = {}, additional_log_info = {})
      JourneyService::Request.new(associated_journey_path, :get, uuid, request_headers, request_params, additional_log_info).response.data
    end

    private

    def user_locale
      Helpdesk::Utils::LocaleMethods.set_locale
    end

    def set_current_user
      all_users = Account.current.all_users.where(deleted: false, blocked: false)
      user = Thread.current[:observer_doer_id] ? all_users.find_by(id: Thread.current[:observer_doer_id]) : all_users.first
      user.make_current
    end

    def request_headers
      Channel::Iam::JourneyServiceAuthenticator.new('').send(:build_channel_headers)
    end

    def journey_path
      JourneyService::Constants::JOURNEY_META_PATH
    end

    def activity_path(journey_id)
      JourneyService::Constants::ACTIVITY_META_PATH % { journey_id: journey_id }
    end

    def placeholder_path(journey_id)
      JourneyService::Constants::PLACEHOLDER_META_PATH % { journey_id: journey_id }
    end

    def associated_journey_path
      JourneyService::Constants::ASSOCIATED_JOURNEY_PATH
    end
  end
end
