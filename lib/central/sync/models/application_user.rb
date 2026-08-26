# frozen_string_literal: true

module Central::Sync::Models
  class ApplicationUser < Base
    attr_reader :user_id, :application_id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'cmdb_application_users',
        updated_at: 'cmdb_application_users'
      },
      in: {
        id: 'cmdb_application_users',
        application_id: 'cmdb_application_users'
      },
      equals: {
        user_id: 'cmdb_application_users'
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @user_id = args[:user_id]
      @application_id = args[:application_id]
    end

    private

    def association
      :cmdb_application_users
    end
  end
end
