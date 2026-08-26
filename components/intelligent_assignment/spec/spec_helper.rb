# frozen_string_literal: true
require_relative '../../../spec/spec_helper'

Dir[Rails.root.join('components/intelligent_assignment/spec/helper/intelligent_assignment/*.rb')].each do |file|
  require file
end
