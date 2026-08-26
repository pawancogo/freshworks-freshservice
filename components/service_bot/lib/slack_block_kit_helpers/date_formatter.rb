# frozen_string_literal: true
require Rails.root.join('lib/date_time_formatter')

module SlackBlockKitHelpers
  module DateFormatter
    extend DateTimeFormatter
  end
end
