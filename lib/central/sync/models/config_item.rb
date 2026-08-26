# frozen_string_literal: true

module Central::Sync::Models
  class ConfigItem < Base
    attr_reader :display_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_config_items',
        updated_at: 'cmdb_config_items'
      },
      in: {
        display_id: 'cmdb_config_items',
        id: 'cmdb_config_items'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @display_id = args[:display_id]
    end

    private

    def association
      :config_items
    end
  end
end
