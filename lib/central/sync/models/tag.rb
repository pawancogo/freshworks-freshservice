# frozen_string_literal: true

module Central::Sync::Models
  class Tag < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
        in: {
            id: 'helpdesk_tags'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :tags
    end
  end
end
