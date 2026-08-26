# frozen_string_literal: true
module WorkflowNodes
  module Action
    class ActionValidator
      attr_reader :data

      def initialize(data)
        @data = data
      end

      def validate
        if data.nil?
          error_object = WorkflowNodes::Errors::InvalidDataError.new('DATA_CANNOT_BE_EMPTY')
          raise error_object
        end

        data[:actions].each do |action|
          begin
            validator = Object.const_get("WorkflowNodes::Action::#{action[:name].to_s.split('_').map(&:capitalize).join}::Validator")
            obj = validator.new(action)
            unless obj.validate
              error_object = WorkflowNodes::Errors::InvalidDataError.new(obj.errors.messages)
              raise error_object
            end
          rescue NameError => _e
            false
          end
        end
        true
      end
    end
  end
end
