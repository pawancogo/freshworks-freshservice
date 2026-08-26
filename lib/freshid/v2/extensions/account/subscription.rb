# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module Account
        # Subscription extension class for Freshid V2
        class Subscription < Freshid::V2::Extensions::Account::Account
          # List of attributes that trigger a sync when changed
          CHANGE_SET_LIST = %w[state subscription_plan_id].freeze

          # Returns meta information for the given entity
          #
          # @param entity [Object] the subscription entity
          # @return [Hash] meta information of the account associated with the subscription
          def meta(entity)
            super(entity.account)
          end

          # Returns payload information for the given entity
          #
          # @param entity [Object] the subscription entity
          # @return [Hash] payload information of the account associated with the subscription
          def payload(entity)
            {
              domain: entity.account.full_domain,
              name: entity.account.name,
              external_id: entity.account.id.to_s,
              time_zone: entity.account.time_zone,
              account_extensions: {
                subscription_state: entity.state,
                subscription_plan_id: entity.subscription_plan_id,
                external_domain: entity.account.full_domain,
                helpdesk_name: entity.account.helpdesk_name
              }
            }
          end

          # Determines if the subscription should be synced
          #
          # @param subscription [Object] the subscription entity
          # @param action [Symbol, nil] the action being performed (optional)
          # @return [Boolean] true if the subscription should be synced, false otherwise
          def sync?(subscription, action = nil)
            # Sync only if any of the watched attributes(CHANGE_SET_LIST) have changed
            subscription.previous_changes.slice(*CHANGE_SET_LIST).any? { |_, change| change.last.present? }
          end
        end
      end
    end
  end
end
