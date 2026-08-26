require_relative '../../spec_helper'

module Software
  RSpec.describe SaasManagementController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }
    include(JsonPattern)
    before { setup }
    it("add trial addon when the feature is not already there") do
      begin
        (get(:add_trial_addon, construct_params({}))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(true).to(eq(actual_response["trial_enabled"])))
      ensure
        (@account.features.saas_app_management_trial.destroy
        subscription = @account.subscription_from_cache
        subscription.clear_saas_info_key("trialed_saas_management")
        subscription.save)
      end
    end
    it("add trial addon when the feature is already there") do
      begin
        (subscription = @account.subscription
        subscription.trialed_saas_management = true
        subscription.save
        get(:add_trial_addon, construct_params({}))
        actual_response = parse_response(response.body)
        expect(false).to(eq(actual_response["trial_enabled"])))
      ensure
        (subscription.clear_saas_info_key("trialed_saas_management")
        subscription.save)
      end
    end
  end
end
