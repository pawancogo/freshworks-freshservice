# frozen_string_literal: true

module Central::Sync::Models
  class Agent < Base
    attr_reader :user_id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'agents',
            updated_at: 'agents',
        },
        equals: {
            user_id: 'agents'
        },
        in: {
          id: 'agents'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @user_id = args[:user_id]
    end

    private

    def association
      :agents
    end
  end
end
