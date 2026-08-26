# frozen_string_literal: true
class Current
  class Ocs
    def self.ocs_triggered!
      RequestStore[:ocs_triggered_event] = true
    end

    def self.ocs_triggered?
      !!RequestStore[:ocs_triggered_event]
    end
  end
end
