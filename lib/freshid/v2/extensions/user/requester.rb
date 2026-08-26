  # frozen_string_literal: true

  module Freshid
    module V2
      module Extensions
        module User
          # Requester extension class for Freshid V2
          class Requester < Base
            # List of attributes that trigger a sync when changed
            CHANGE_SET_LIST = %w[helpdesk_agent user_role email].freeze

            # Returns a new instance of Freshid::V2::Models::User
            #
            # @return [Freshid::V2::Models::User] a new user model instance
            def model
              Freshid::V2::Models::User.new({ uuid: context[:user][:freshid_uuid], id: context[:user][:freshid_uuid] })
            end

            # Returns meta information for the given entity
            #
            # @param entity [Object] the user entity
            # @return [Hash] meta information of the user
            def meta(entity)
              {
                account: {
                  full_domain: entity.account.full_domain,
                  organisation_domain: entity.account.organisation_domain
                },
                user: {
                  freshid_uuid: entity.instance_of?(::Agent) ? entity.user.freshid_uuid : entity.freshid_uuid
                }
              }
            end

            # Returns payload information for the given entity
            #
            # @param entity [Object] the user entity
            # @return [Hash] payload information of the user
            def payload(entity)
              is_agent = entity.instance_of?(::Agent)
              payload = {
                user:
                  {
                    account_domain: entity.account.full_domain,
                    user_access_type: is_agent ? (entity.occasional ? :IT_OCCASIONAL_AGENT : :FULL_TIME_AGENT) : :IT_REQUESTER
                  },
                user_account:{
                    account_identifier: entity.account.freshid_account_id.to_s,
                    product_user_id: is_agent ? entity.user.id.to_s : entity.id.to_s,
                    user_extensions: {
                      helpdesk_agent:  is_agent ? 1 : 0,
                      user_role: is_agent ? entity.user.user_role : entity.user_role
                    }
                }
              }
              payload[:user_account][:user_extensions][:license_type] = ::Agent.license_types[entity.license_type] if is_agent
              payload
            end

            # Determines if the user should be synced
            #
            # @param user [Object] the user entity
            # @param action [Symbol, nil] the action being performed (optional)
            # @return [Boolean] true if the user should be synced, false otherwise
            def sync?(user, action = nil)
              # 1. Sync only if the given user is not a Agent && there is a associated freshid user exists
              return false if user.helpdesk_agent || user.freshid_uuid.nil?

              # 2. Sync Always on create action
              return true if action == :create

              # 3. Sync only if any of the watched attributes of agent(CHANGE_SET_LIST) have changed
              user.previous_changes.slice(*CHANGE_SET_LIST).any? { |_, change| change.last != nil } || restore?(user)
            end

            # Determines if the user was restored
            #
            # @param user [Object] the user entity
            # @return [Boolean] true if the user was restored, false otherwise
            def restore?(user)
              # {"deleted"=>[true, false]}
              user.previous_changes['deleted']&.last == false && !user.deleted
            end

            # Updates the user with the given payload
            #
            # @param payload [Hash] the payload data for the update
            # @raise [FreshidExtensionError] if the update response is nil
            def update(payload)
              response = model.update(payload[:user], context[:account][:organisation_domain], false, payload[:user_account])
              raise FreshidExtensionError, 'Freshid user update failed' if response.nil?

              # Increment permission version after successful user update to FreshID
              # Tracks changes to: user_access_type, product_user_id, helpdesk_agent
              Users::Permissions::VersionManager.increment_if_successful(response)

              response
            end

            def sync_extensions(entity, transaction_action)
              sync_needed = sync?(entity, transaction_action)
              is_restore = restore?(entity) unless sync_needed
              sync_needed ||= is_restore
              Rails.logger.info("User #{entity.id} - freshid extensions sync_needed: #{sync_needed} - transaction: #{transaction_action}")
              return unless sync_needed

              enqueue_freshid_update(entity, is_restore, transaction_action)
            end

            def enqueue_freshid_update(entity, is_restore, transaction_action)
              super((is_restore && entity.agent?) ? entity.agent : entity, transaction_action, entity.jit_user)
              system_user = SystemUser.new
              return unless system_user.sync?(entity, transaction_action)

              system_user.enqueue_freshid_update(entity, transaction_action, false)
              Rails.logger.info("System_User #{entity.id} - freshid extensions sync enqueued")
            end
          end
        end
      end
    end
  end
