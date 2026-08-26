# frozen_string_literal: true

module Itil
  class SharedPicklistValueService < ApplicationService
    attr_reader :choices, :picklists, :parent, :level, :attr

    def initialize(args)
      @choices = args[:choices]
      @picklists = args[:picklists]
      @parent = args[:parent]
      @level = args[:level]
      @attr = args[:attr]
    end

    def process_choices
      # choices_to_remove = picklists.map(&attr) - choices.map { |c| c[attr] } # delete is not supported today.
      current_picklists = picklists.where("#{attr}": choices.pluck(attr)).index_by(&attr)

      choices.each do |choice|
        current_tree = current_picklists.dig(choice[attr])
        process_nested_choice(choice, current_tree)
      end
      # clear_category_picklists(choices_to_remove)
    end

    private

    def process_nested_choice(choice, current_tree)
      if current_tree
        handle_existing_choice(choice, current_tree)
      else
        build_new_choice(choice)
      end
    end

    def handle_existing_choice(choice, current_tree)
      current_tree.value = choice[:label]
      current_tree.position = choice[:position]
      key = (choice[:level] == 1) ? :sub_picklist_values : :item_picklist_values
      process_choices_recursive(choice[:nested_options], current_tree.public_send(key), current_tree) if level != 3 && choice[:nested_options].present?
      current_tree.save if current_tree.changed?
    end

    def process_choices_recursive(choices, picklists, parent)
      Itil::SharedPicklistValueService.new(choices: choices, picklists: picklists, parent: parent, level: level + 1, attr: attr).process_choices
    end

    def build_new_choice(choice)
      attributes = { value: choice[:label], position: choice[:position], api_name: choice[:api_name] }
      attributes.merge!(choices: choice[:nested_options]) if choice[:nested_options]

      parent_vl = if parent.instance_of?(Account)
        Account.current.category_picklist_values.build(attributes)
      elsif choice[:nested_options].present?
        parent.sub_picklist_values.build(attributes)
      else
        parent.sub_picklist_values.build(attributes.except(:nested_options))
      end

      parent_vl&.save
    end

    def clear_category_picklists(choices_to_remove)
      Itil::SharedPicklistValue.where("#{attr}": choices_to_remove).destroy_all if choices_to_remove.present?
    end
  end
end
