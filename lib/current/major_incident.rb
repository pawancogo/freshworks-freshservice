# frozen_string_literal: true
class Current
  class MajorIncident
    def self.mim_event!
      RequestStore[:mim_event] = true
    end

    def self.mim_event?
      !!RequestStore[:mim_event]
    end
  end
end
