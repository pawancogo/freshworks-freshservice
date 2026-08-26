# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      class Factory
        EXTENSION_CLASS_NAME = {
          user: Freshid::V2::Extensions::User::Requester,
          agent: Freshid::V2::Extensions::User::Agent,
          account: Freshid::V2::Extensions::Account::Account,
          subscription: Freshid::V2::Extensions::Account::Subscription,
          system_user: Freshid::V2::Extensions::User::SystemUser,
          portal: Freshid::V2::Extensions::Account::Portal,
          account_additional_settings: Freshid::V2::Extensions::Account::AccountAdditionalSetting,
          config: Freshid::V2::Extensions::Account::Config
        }.freeze

        def self.for(type, attributes)
          (EXTENSION_CLASS_NAME[type&.underscore&.to_sym]).new(attributes)
        end
      end
    end
  end
end
