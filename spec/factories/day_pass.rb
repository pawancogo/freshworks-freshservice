# frozen_string_literal: true

FactoryBot.define do
  factory :day_pass_usage, class: 'DayPassUsage' do
    association :user, factory: :user
    usage_info { { controller: 'controller', action: 'action' } }
    granted_on { DayPassUsage.start_time }
    created_at { Time.current }
    updated_at { Time.current }
  end

  factory :day_pass_purchase, class: 'DayPassPurchase' do
    association :user, factory: :user
    paid_with { DayPassPurchase::PAID_WITH[:credit_card] }
    status { DayPassPurchase::STATUS[:success] }
    quantity_purchased { 10 }
    source { DayPassPurchase::SOURCE_BY_NAME[:system] }
    created_at { Time.current }
    updated_at { Time.current }
  end
end
