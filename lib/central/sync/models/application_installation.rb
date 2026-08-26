# frozen_string_literal: true

module Central::Sync::Models
  class ApplicationInstallation < Base
    attr_reader :application_id, :config_item_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_application_installations',
        updated_at: 'cmdb_application_installations'
      },
      in: {
        id: 'cmdb_application_installations',
        application_id: 'cmdb_application_installations',
        config_item_id: 'cmdb_application_installations'
      }
    }.deep_freeze

    private

    def initialize(args)
      super(args)
      @application_id = args[:application_id]
      @config_item_id = args[:config_item_id]
    end

    def association
      :cmdb_application_installations
    end
  end
end
