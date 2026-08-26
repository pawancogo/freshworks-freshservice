# frozen_string_literal: true
module TimeOff
  class UserValidator
    def self.valid_user?(user_id)
      Account.current.agents_details_from_cache.any? { |x| x.id == user_id }
    end
  end
end
