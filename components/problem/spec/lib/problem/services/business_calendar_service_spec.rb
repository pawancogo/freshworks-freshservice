# frozen_string_literal: true
require Rails.root.join('spec/lib/shared_examples/services/business_calendar_service_spec.rb')
RSpec.describe Problem::Services::BusinessCalendarService do
  include Itil::ProblemHelper

  it_behaves_like 'Business Calendar Service', 'problem'
end
