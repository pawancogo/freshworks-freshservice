# frozen_string_literal: true

module Central::Sync::Models
  class TagUse < Base
    attr_reader :taggable_id, :taggable_type

    FILTER_ATTRIBUTES = {
        equals: {
            taggable_id: 'helpdesk_tag_uses',
            taggable_type: 'helpdesk_tag_uses'
        },
        in: {
          id: 'helpdesk_tag_uses'
        }
    }.deep_freeze

    def initialize(args)
      super(args)
      @taggable_id, @taggable_type = parse_taggable_id_and_type(args)
    end

    private

    def association
      :tag_uses
    end

    def parse_taggable_id_and_type(args)
      return [args[:ticket_id], 'Helpdesk::Ticket'] if args[:ticket_id].present?
      [args[:user_id], 'User'] if args[:user_id].present?
    end
  end
end
