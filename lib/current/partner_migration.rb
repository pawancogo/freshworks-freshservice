# frozen_string_literal: true

class Current
  module PartnerMigration
    extend self

    def enable_partner_migration!
      RequestStore[:partner_migration] = true
    end

    def partner_migration_enabled?
      !!RequestStore[:partner_migration]
    end

    def disable_partner_migration!
      RequestStore[:partner_migration] = nil
    end
  end
end
