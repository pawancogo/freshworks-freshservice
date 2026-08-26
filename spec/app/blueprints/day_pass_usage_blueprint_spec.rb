require 'spec_helper'

describe DayPassUsageBlueprint do

  describe "JSON render" do

    it "should render central skeleton" do
      expected_keys = %w(user_id usage_info account_id remaining_day_passes granted_on created_at updated_at)
      user = FactoryBot.build_stubbed(:user, account: Account.current)
      day_pass_usage = FactoryBot.build_stubbed(
        :day_pass_usage,
        account: Account.current,
        user: user,
        granted_on: DayPassUsage.start_time,
        usage_info: { controller: 'controller', action: 'action' }
      )
      day_pass_usage.available_passes = Account.current.day_pass_config.available_passes
      json = DayPassUsageBlueprint.render_as_json(day_pass_usage, view: :central_skeleton)
      (json.keys & expected_keys).should match_array(expected_keys)
    end
  end
end
