# frozen_string_literal: true
module Admin
  module AwsNativeAppDeprecationConfigurationTestHelper
    def create_deprecation_of_aws_native_app_data
      time = Time.now.utc
      acceptance_details = { deprecate_flag: true, warning_enable_time: time, deprecation_time: time + 25.days }
      AwsNativeAppDeprecation.set(Account.current.id, acceptance_details)
    end

    def agent_assertions(user, support_help_needed)
      data = AwsNativeAppDeprecation.get(Account.current.id)
      assert(data.present?)
      time_assertions(data)
      assert_equal(data['deprecate_flag'], 'true')
      assert_equal(data['agent_accepted'], 'true')
      assert_equal(data['id'], "#{user.id}")
      assert_equal(data['email'], "#{user.email}")
      assert_equal(data['name'], "#{user.name}")
      assert_equal(data['support_help_needed'], "#{support_help_needed}")
    end

    def time_assertions(data)
      assert(data['agent_agreement_time'].present?)
      assert(data['warning_enable_time'].present?)
      assert(data['deprecation_time'].present?)
    end
  end
end
