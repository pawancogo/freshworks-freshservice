# frozen_string_literal: true

module Freshid
  module V2
    module Extensions
      module Account
        class AccountAdditionalSetting < Freshid::V2::Extensions::Account::Account
          CHANGE_SET_LIST = %w[date_format additional_settings flags].freeze

          def meta(entity)
            super(entity.account)
          end

          def payload(entity)
            {
              domain: entity.account.full_domain,
              account_extensions: {
                date_format: entity.date_format.to_s,
                time_format: (entity.additional_settings.try(:[], :time_format) || FsTimeFormat::TIME_FORMATS[:default]),
                itam_version: entity.account.itam_powered_from_device42? ? AccountConstants::DEVICE42_ITAM_VERSION : AccountConstants::FRESHSERVICE_ITAM_VERSION
              }
            }
          end

          def sync?(entity, action = nil)
            return true if action == :create || entity.previous_changes.key?(:date_format)
            # Check for flags changes
            if entity.previous_changes.key?(:flags)
              old_flags = entity.previous_changes[:flags]&.first || {}
              new_flags = entity.flags || {}
              return old_flags['itam_powered_from_device42'] != new_flags['itam_powered_from_device42']
            end
            return false unless entity.previous_changes.key?(:additional_settings)

            old_time_format, new_time_format =
              entity.previous_changes[:additional_settings].map { |settings| settings&.dig(:time_format) }

            old_time_format != new_time_format
          end
        end
      end
    end
  end
end
