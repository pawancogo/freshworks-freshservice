# frozen_string_literal: true
module Users
  module Services
    module ConditionFilters
      module Presenters
        class Fields < Shared::Services::ConditionFilters::Presenters::Base
          def field_choices
            choices_hash
          end

          private

          def choices_hash
            case field_type.to_sym
            when :default_time_zone
              Va::Constants::AVAILABLE_TIMEZONES.to_h
            when :default_language
              Va::Constants::AVAILABLE_LOCALES.to_h
            when :default_location_id
              Locations::Services::PublicInterface.new.locations_name_by_id
            when :default_time_format
              field.choices.collect { |x| { x[:value] => x[:name] } }.reduce({}, :merge)
            when :custom_dropdown
              field.choices.collect { |ch| { ch[:name] => ch[:value] } }.reduce({}, :merge)
            else
              {}
            end
          end
        end
      end
    end
  end
end
