# frozen_string_literal: true
module Task
  module Services
    module ConditionFilters
      module Presenters
        class Fields < Shared::Services::ConditionFilters::Presenters::Base
          CONDITION_IGNORE_FIELDS = Set.new(%w[description planned_effort due_date])
          ACTION_IGNORE_FIELDS = Set.new(%w[title due_date])

          def customise_choices?
            field_type.to_sym == :custom_dropdown
          end

          def field_choices
            if status_field?
              filtered_choices = field.choices.reject { |c| !c.active? }
              filtered_choices.each_with_object({}) { |choice, hash| hash[choice.id] = CustomTranslate.label(choice.value) }
            else
              field.choices_hash(true)
            end
          end
          alias_method :customised_choices, :field_choices

          def ignore_condition?
            CONDITION_IGNORE_FIELDS.include?(field.name)
          end

          def ignore_action?
            ACTION_IGNORE_FIELDS.include?(field.name)
          end

          private

          def status_field?
            field.name == Task::Status::STATUS_FIELD_NAME
          end
        end
      end
    end
  end
end
