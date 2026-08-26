# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module User
        # Agent extension class for Freshid V2
        class Agent < Base
          # List of attributes that trigger a sync when changed
          CHANGE_SET_LIST = %w[user_role license_type occasional].freeze

          # Returns meta information for the given entity
          #
          # @param entity [Object] the agent entity
          # @return [Hash] meta information of the user associated with the agent
          def meta(entity)
            {
              account: {
                full_domain: entity.account.full_domain,
                organisation_domain: entity.account.organisation_domain
              },
              user: {
                freshid_uuid: entity.user.freshid_uuid
              }
            }
          end

          # Returns a new instance of Freshid::V2::Models::User
          #
          # @return [Freshid::V2::Models::User] a new user model instance
          def model
            ::Freshid::V2::Models::User.new({ uuid: context[:user][:freshid_uuid], id: context[:user][:freshid_uuid] })
          end

          # Returns payload information for the given entity
          #
          # @param entity [Object] the agent entity
          # @return [Hash] payload information of the user associated with the agent
          def payload(entity)
            {
              user:
                {
                  account_domain: entity.account.full_domain,
                  user_access_type: (entity.occasional ? :IT_OCCASIONAL_AGENT : :FULL_TIME_AGENT)
                },
              user_account:
                {
                  account_identifier: entity.account.freshid_account_id.to_s,
                  product_user_id: entity.user.id.to_s,
                  user_extensions:
                    {
                      helpdesk_agent: 1,
                      user_role: entity.user.user_role,
                      license_type: ::Agent.license_types[entity.license_type]
                    }
                }
            }
          end

          # Determines if the agent should be synced
          #
          # @param agent [Object] the agent entity
          # @param action [Symbol, nil] the action being performed (optional)
          # @return [Boolean] true if the agent should be synced, false otherwise
          def sync?(agent, action = nil)
            # 1. Sync only if there is associated freshid user exists
            return false if agent.user.freshid_uuid.nil?
            # 2. Sync Always on create action
            return true if action == :create

            # 3. Sync only if any of the watched attributes of agent(CHANGE_SET_LIST) have changed
            agent.previous_changes.slice(*CHANGE_SET_LIST).any? { |_, change| !change.last.nil? }
          end

          def enqueue_freshid_update(entity, transaction_action)
            super(entity, transaction_action, false)
          end

          def update(payload)
            response = model.update(payload[:user], context[:account][:organisation_domain], false, payload[:user_account])
            raise FreshidExtensionError, 'Freshid agent update failed' if response.nil?

            # Increment permission version after successful user update to FreshID
            # Tracks changes to: user_access_type, product_user_id, helpdesk_agent
            Users::Permissions::VersionManager.increment_if_successful(response)

            response
          end
        end
      end
    end
  end
end
