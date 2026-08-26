# frozen_string_literal: true
class Billing::Events::CardDeleted < Billing::Events::Base
  def execute
    subscription.update(card_number: nil, card_expiration: nil)
  end
end
