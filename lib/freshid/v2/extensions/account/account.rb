# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module Account
        # Account extension class for Freshid V2
        class Account < Base
          # List of attributes that trigger a sync when changed
          CHANGE_SET_LIST = %w[full_domain helpdesk_name time_zone].freeze

          # Returns meta information for the given entity
          #
          # @param entity [Object] the account entity
          # @return [Hash] meta information of the account
          def meta(entity)
            {
              account: {
                full_domain: account_full_domain(entity),
                organisation_domain: entity.organisation_domain
              }
            }
          end

          # Returns payload information for the given entity
          #
          # @param entity [Object] the account entity
          # @return [Hash] payload information of the account
          def payload(entity)
            {
              domain: entity.full_domain,
              name: entity.name,
              external_id: entity.id.to_s,
              time_zone: entity.time_zone,
              locale: fid_locale(entity),
              account_extensions: {
                subscription_state: entity.subscription.state,
                subscription_plan_id: entity.subscription.subscription_plan_id,
                external_domain: entity.full_domain,
                helpdesk_name: entity.helpdesk_name
              }
            }
          end

          # Returns a new instance of Freshid::V2::Models::Account
          #
          # @return [Freshid::V2::Models::Account] a new account model instance
          def model
            Freshid::V2::Models::Account.new({ domain: context[:account][:full_domain] })
          end

          # Determines if the account should be synced
          #
          # @param account [Object] the account entity
          # @param action [Symbol, nil] the action being performed (optional)
          # @return [Boolean] true if the account should be synced, false otherwise
          def sync?(account, action = nil)
            # Always sync on every create
            return true if action == :create

            # Sync only if any of the watched attributes(CHANGE_SET_LIST) have changed
            account.previous_changes.slice(*CHANGE_SET_LIST).any? { |_, change| change.last.present? }
          end

          # Updates the account with the given payload
          #
          # @param payload [Hash] the payload data for the update
          # @raise [FreshidExtensionError] if the update response is nil
          def update(payload)
            response = model.update(payload, context[:account][:organisation_domain])
            raise FreshidExtensionError, 'Freshid account update failed' if response.nil?
          end

          def enqueue_freshid_update(entity, transaction_action)
            super(entity, transaction_action, false)
          end

          private

          def account_full_domain(entity)
            if entity.previous_changes.key?('full_domain') && entity.previous_changes['full_domain'].first.present?
              entity.previous_changes['full_domain'].first
            else
              entity.full_domain
            end
          end

          def fid_locale(entity)
            portal_lang = entity.main_portal_from_cache&.language.presence || 'en'
            ::User::FRESHID_LANGUAGE_MAPPING_INVERT[portal_lang].to_s
          end
        end
      end
    end
  end
end
