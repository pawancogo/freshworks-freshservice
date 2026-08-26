# frozen_string_literal: true
module Software
  class ApplicationUserDrop < BaseDrop
    self.liquid_attributes += [:name]
    include CurrencyMethods

    DOMAIN_LABEL = 'domain'
    AWS_ACCOUNT_LABEL = 'account'

    def initialize(source)
      super source
    end

    delegate :id, :user_name, :user_department_name, :user, :application, :usage_percentage, :license_name, to: :source

    delegate :workspace, to: :source

    def created_at
      in_user_time_zone(@source.created_at)
    end

    def created_at_iso
      date_in_iso(@source.created_at)
    end

    def updated_at
      in_user_time_zone(@source.updated_at)
    end

    def updated_at_iso
      date_in_iso(@source.updated_at)
    end

    def first_used
      in_user_time_zone(@source.first_used)
    end

    def last_used
      in_user_time_zone(@source.last_used)
    end

    def allocated_date
      in_user_time_zone(@source.allocated_date)
    end

    def application
      @source.application
    end

    def sources
      @source.source_names.join(',')
    end

    def user_state
      return I18n.t('accounts.show.inactive') if @source.staleness?
      I18n.t('accounts.show.active')
    end
  end
end
