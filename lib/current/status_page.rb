# frozen_string_literal: true
class Current
  class StatusPage
    def self.fst_data_migration!
      RequestStore[:fst_data_migration] = true
    end

    def self.fst_data_migration?
      !!RequestStore[:fst_data_migration]
    end
  end
end
