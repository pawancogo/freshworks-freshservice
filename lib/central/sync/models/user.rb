# frozen_string_literal: true

module Central::Sync::Models
  class User < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'users',
        updated_at: 'users'
      },
      in: {
        id: 'users',
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :all_users
    end
  end
end
