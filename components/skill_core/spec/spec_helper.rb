# frozen_string_literal: true

require_relative '../../../spec/spec_helper'

Dir[Rails.root.join('components/skill_core/spec/helper/skill_core/*.rb')].each do |file|
  require file
end
