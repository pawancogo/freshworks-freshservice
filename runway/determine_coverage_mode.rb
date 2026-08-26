#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'shellwords'
require_relative '../lib/simple_cov_helper'

decision = SimpleCovHelper.coverage_decision(
  disable_coverage: ENV['DISABLE_COVERAGE'] == 'true',
  branch: ENV['BRANCH'],
  diff_files: ENV['DIFF_FILES']
)

output_format = ARGV[0].to_s

if output_format == 'json'
  puts JSON.generate(decision.transform_keys(&:to_s))
  exit 0
end

decision.each do |key, value|
  shell_key = key.to_s.upcase
  shell_value = value.nil? ? '' : value.to_s
  puts "export #{shell_key}=#{Shellwords.escape(shell_value)}"
end
