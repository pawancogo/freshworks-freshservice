# frozen_string_literal: true

module Ams
  class DeleteAccountService
    include Constants
    def perform(args)
      delete_account(args)
      delete_config
    end

    private

    def delete_account(args)
      @response = ProxyService.new({}, delete_url(args[:ams_config]['ams_account_id']), :DELETE, args).perform
    end

    def delete_url(ams_account_id)
      "#{CHANNEL_ENDPOINTS[:ams_account]}/#{ams_account_id}"
    end

    # Destroy all the alert_management configs without workspace scope.
    # And it will clear the configs from the cache.
    def delete_config
      return unless Account.current

      ::Config.unscoped_config(:alert_management).includes(:workspace).each do |config|
        config.workspace.make_current

        config.destroy
      end
    end
  end
end
