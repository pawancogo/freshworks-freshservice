# frozen_string_literal: true

module Central::Sync::Models
  class Vendor < Base
    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'itil_vendors',
        updated_at: 'itil_vendors'
      },
      in: {
        id: 'itil_vendors'
      }
    }.deep_freeze

    private

    def association
      :itil_vendors
    end
  end
end
