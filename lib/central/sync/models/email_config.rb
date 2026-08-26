# frozen_string_literal: true

module Central::Sync::Models
  class EmailConfig < Base
    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'email_configs',
            updated_at: 'email_configs'
        },
        in: {
            id: 'email_configs'
        }
    }.deep_freeze

    private

    def association
      :all_email_configs
    end
  end
end
