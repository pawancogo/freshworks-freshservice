# frozen_string_literal: true
class Billing::Events::CardAdded < Billing::Events::Base
  def execute
    subscription.update(card_number: content.dig(:card, :masked_number), card_expiration: card_expiry)
  end

  private

  def card_expiry
    card = content.dig(:card)
    "#{'%02d' % card.dig(:expiry_month)}-#{card.dig(:expiry_year)}"
  end
end
