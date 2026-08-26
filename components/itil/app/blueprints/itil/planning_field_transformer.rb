# frozen_string_literal: true
module Itil
  class PlanningFieldTransformer < Blueprinter::Transformer
    def transform(result_hash, object, options = {})
      if object.respond_to?(:problem)
        result_hash.tap do |result_hash|
          result_hash[:problem_id] = object.problem.display_id
          result_hash[:name] = object.name
        end
      elsif object.respond_to?(:change)
        result_hash.tap do |result_hash|
          result_hash[:change_id] = object.change.display_id
          field_name = object.name
          result_hash[:name] = defined?(object.field_id) ? field_name[0..field_name.rindex('_') - 1] : field_name
        end
      elsif object.respond_to?(:release)
        result_hash.tap do |result_hash|
          result_hash[:release_id] = object.release.display_id
          result_hash[:name] = object.name
        end
      end
    end
  end
end
