# frozen_string_literal: true
module Software
  class ApplicationDrop < BaseDrop
    self.liquid_attributes += [:name]
    include CurrencyMethods

    DOMAIN_LABEL = 'domain'
    AWS_ACCOUNT_LABEL = 'account'

    def initialize(source)
      super source
    end

    delegate :name, :description, :workspace_name, :status_name, :type_name, :category_name,
             :manufacturer_name, :installation_count, :user_count, :contract_value,
             :manager_email, :notes, :source_names, to: :source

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
  end
end
