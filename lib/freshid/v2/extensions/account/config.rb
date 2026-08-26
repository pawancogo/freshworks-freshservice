# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module Account
        class Config < Freshid::V2::Extensions::Account::Account
          def meta(entity)
            super(entity.account)
          end

          def payload(entity)
            {
              domain: entity.account.full_domain,
              account_extensions: {
                ams_full_domain: entity.destroyed? ? '' : entity.config&.dig(:url)
              }
            }
          end

          def sync?(entity, action = nil)
            return false unless entity.config_type == ::Config::TYPES[:alert_management]
            return false unless entity.workspace_id == Workspace.global_workspace&.display_id
            return true if action == :create || action == :destroy

            old_ams_domain, new_ams_domain =
              entity.previous_changes[:config]&.map { |settings| settings&.dig(:url) }

            old_ams_domain != new_ams_domain
          end

          def enqueue_freshid_update(entity, transaction_action)
            super(entity, transaction_action)
          end
        end
      end
    end
  end
end
