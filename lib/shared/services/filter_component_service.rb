# frozen_string_literal: true
module Shared
  module Services
    class FilterComponentService < ApplicationService
      attr_reader :modules, :main_module

      def initialize(modules:, main_module:)
        @modules = Array(modules)
        @main_module = main_module
      end

      def call
        widget_data = []
        modules.each do |module_name|
          factory_klass = Shared::Services::ConditionFilters::Factory.build(module_name: module_name, main_module: main_module)
          widget_data << factory_klass.conditions_data
        end
        widget_data
      end
    end
  end
end
