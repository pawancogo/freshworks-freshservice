# frozen_string_literal: true
included_tags = RSpec::Core::ConfigurationOptions.new(ARGV)
                                                 .instance_variable_get(:@filter_manager_options) || []
included_tags = included_tags.find { |type, _| type == :include }&.last || {}

ROOT = File.expand_path(File.join(File.dirname(__FILE__)) + '/..')

if included_tags[:type] == 'unit'
  require_relative 'unit_spec_helper'
elsif included_tags[:type] == 'request'
  require_relative 'integration_spec_helper'
else
  require_relative 'spec_helper'
end
