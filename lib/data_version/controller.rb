# frozen_string_literal: true

module DataVersion
  module Controller
    extend ActiveSupport::Concern

    included do
      after_action :set_account_data_version, if: :private_api?, unless: :channel_api?
    end

    private

    def set_account_data_version
      response.headers['X-Account-Data-Version'] = DataVersion::Account.get(::Account.current.id)
      response.headers['X-Account-Strategies-Version'] = AccountConstants::ACCOUNT_STRATEGIES_VERSION
    end
  end
end
