# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module Account
        class Portal < Freshid::V2::Extensions::Account::Account
          CHANGE_SET_LIST = %w[main_portal language].freeze

          def meta(entity)
            super(entity.account)
          end

          def payload(entity)
            {
              domain: entity.account.full_domain,
              locale: ::User::FRESHID_LANGUAGE_MAPPING_INVERT[entity.language].to_s
            }
          end

          def sync?(entity, action = nil)
            return false unless entity.main_portal
            return true if action == :create

            entity.previous_changes.slice(*CHANGE_SET_LIST).any? { |_, change| change.last.present? }
          end

          def enqueue_freshid_update(entity, transaction_action)
            super(entity, transaction_action)
          end
        end
      end
    end
  end
end
