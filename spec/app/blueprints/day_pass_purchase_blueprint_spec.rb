require 'spec_helper'

describe DayPassPurchaseBlueprint do

  describe "JSON render" do

    it "should render central skeleton" do
      expected_keys = %w(paid_with payment_type payment_id status quantity_purchased status_message source performed_by account_id remaining_day_passes created_at updated_at)
      performer = FactoryBot.build_stubbed(:user, account: Account.current)
      day_pass_purchase = FactoryBot.build_stubbed(
        :day_pass_purchase,
        account: Account.current,
        user: performer,
        paid_with: DayPassPurchase::PAID_WITH[:credit_card],
        status: DayPassPurchase::STATUS[:success],
        quantity_purchased: 10,
        source: DayPassPurchase::SOURCE_BY_NAME[:system]
      )
      day_pass_purchase.available_passes = Account.current.day_pass_config.available_passes
      json = DayPassPurchaseBlueprint.render_as_json(day_pass_purchase, view: :central_skeleton)
      (json.keys & expected_keys).should match_array(expected_keys)
    end
  end
end
