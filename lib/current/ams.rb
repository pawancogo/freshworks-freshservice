# frozen_string_literal: true
class Current
  class Ams
    def self.ams_triggered!
      RequestStore[:ams_triggered_event] = true
    end

    def self.ams_triggered?
      !!RequestStore[:ams_triggered_event]
    end
  end
end
