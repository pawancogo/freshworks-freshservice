# frozen_string_literal: true
# Added patch for this because initially when we used newrelic_rpm gem we had NewRelic::Agent.notice_error
# Since that is used in many places added a patch for that to handle it
module NewRelic
  module Agent
    extend self

    def notice_error(exception, meta_data = {})
      Sherlock::Agent.notice_error(exception, meta_data)
      return nil
    end
  end
end
