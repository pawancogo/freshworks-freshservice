# frozen_string_literal: true

module Central::Sync::Models
  class Department < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
        between: {
            created_at: 'itil_departments',
            updated_at: 'itil_departments'
        },
        in: {
            id: 'itil_departments'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :departments
    end
  end
end
