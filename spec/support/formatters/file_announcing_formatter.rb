# frozen_string_literal: true

require 'rspec/core/formatters/progress_formatter'

module Formatters
  class FileAnnouncingFormatter < RSpec::Core::Formatters::ProgressFormatter
    RSpec::Core::Formatters.register self, :example_started

    def initialize(output)
      super
      @current_file = nil
    end

    def example_started(notification)
      file = notification.example.metadata[:file_path]
      return if file == @current_file

      output.puts "\nRunning spec #{file} with RSpec seed #{RSpec.configuration.seed}"
      @current_file = file
    end
  end
end
