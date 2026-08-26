# frozen_string_literal: true
module Seeds
  module Account
    class DayPassConfigs < Seeds::BaseFixture
      def seed
        DayPassConfig.seed(:account_id) do |s|
          s.account_id = current_account.id
          s.available_passes = 3
          s.auto_recharge = false
          s.recharge_quantity = 10
        end
      end
    end
  end
end
