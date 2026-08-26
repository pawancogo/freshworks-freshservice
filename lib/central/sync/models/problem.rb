# frozen_string_literal: true

module Central::Sync::Models
  class Problem < Base
    attr_reader :display_id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'itil_problems',
            updated_at: 'itil_problems'
        },
        in: {
            display_id: 'itil_problems',
            id: 'itil_problems'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
    end

    private

    def association
      :problems
    end
  end
end
