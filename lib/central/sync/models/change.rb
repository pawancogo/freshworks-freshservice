# frozen_string_literal: true

module Central::Sync::Models
  class Change < Base
    attr_reader :display_id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'itil_changes',
            updated_at: 'itil_changes'
        },
        in: {
            display_id: 'itil_changes',
            id: 'itil_changes'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
    end

    private

    def association
      :itil_changes
    end
  end
end
