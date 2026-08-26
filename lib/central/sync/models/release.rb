# frozen_string_literal: true

module Central::Sync::Models
  class Release < Base
    attr_reader :display_id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'itil_releases',
            updated_at: 'itil_releases'
        },
        in: {
            display_id: 'itil_releases',
            id: 'itil_releases'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
    end

    private

    def association
      :releases
    end
  end
end
