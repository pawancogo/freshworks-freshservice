# frozen_string_literal: true

module Ams
  class ForgetUserService
    attr_reader :user_id

    def initialize(user_id:)
      @user_id = user_id
    end

    def perform
      ProxyService.new({}, forget_user_url, :PUT).perform if config.present?
    end

    private

    def forget_user_url
      Constants::CHANNEL_ENDPOINTS[:forget_user] % { a_id: config[:ams_account_id], user_id: user_id }
    end

    def config
      @config ||= Ams.account_config&.config
    end
  end
end
