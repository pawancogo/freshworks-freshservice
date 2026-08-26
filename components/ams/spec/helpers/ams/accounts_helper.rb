# frozen_string_literal: true

module Ams
  module AccountsHelper
    def account_data(state = true)
      account = OpenStruct.new
      account.body = {
        id: rand(1..10),
        secret: SecureRandom.hex(140),
        integration_key: SecureRandom.hex(140),
        url: SecureRandom.hex(140),
        state: state
      }.to_json
      account
    end
  end
end
