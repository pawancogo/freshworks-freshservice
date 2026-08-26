# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module User
        # SystemUser extension class for Freshid V2
        class SystemUser < Base
          # Returns meta information for the given entity
          #
          # @param entity [Object] the system user entity
          # @return [Hash] meta information of the user associated with the system user
          def meta(entity)
            {
              account: {
                full_domain: entity.account.full_domain,
                organisation_domain: entity.account.organisation_domain
              },
              user: {
                freshid_uuid: entity.freshid_uuid
              }
            }
          end

          # Returns payload information for the given entity
          #
          # @param entity [Object] the system user entity
          # @return [Hash] payload information of the account associated with the system user
          def payload(entity)
            {
              domain: entity.account.full_domain,
              name: entity.account.name,
              external_id: entity.account.id.to_s,
              account_extensions: {
                subscription_state: entity.account.subscription.state,
                subscription_plan_id: entity.account.subscription.subscription_plan_id,
                external_domain: entity.account.full_domain,
                helpdesk_name: entity.account.helpdesk_name,
                system_user_id: entity.id
              }
            }
          end

          # Returns a new instance of Freshid::V2::Models::Account
          #
          # @return [Freshid::V2::Models::Account] a new account model instance
          def model
            Freshid::V2::Models::Account.new({ domain: context[:account][:full_domain] })
          end

          # Determines if the system user should be synced
          #
          # @param user [Object] the system user entity
          # @param action [Symbol, nil] the action being performed (optional)
          # @return [Boolean] true if the system user should be synced, false otherwise
          def sync?(user, action = nil)
            # Sync only if the current user is system(user_role:1) and action is create
            (action == :create && user.user_role == 1)
          end

          # Updates the system user with the given payload
          #
          # @param payload [Hash] the payload data for the update
          # @raise [FreshidExtensionError] if the update response is nil
          def update(payload)
            response = model.update(payload, context[:account][:organisation_domain])
            raise FreshidExtensionError, 'Freshid - System user update failed' if response.nil?
          end
        end
      end
    end
  end
end
