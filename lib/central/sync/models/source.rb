# frozen_string_literal: true

module Central::Sync::Models
  class Source < Base
    attr_reader :id, :choice_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'itil_field_choices',
        updated_at: 'itil_field_choices'
      },
      in: {
        id: 'itil_field_choices',
        choice_id: 'itil_field_choices'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @choice_id = args[:choice_id]
    end
  end
end
