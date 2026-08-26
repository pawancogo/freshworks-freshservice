
# frozen_string_literal: true

module Central::Sync::Models
  class Group < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'groups',
        updated_at: 'groups'
      },
      in: {
        id: 'groups',
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :groups
    end
  end
end
