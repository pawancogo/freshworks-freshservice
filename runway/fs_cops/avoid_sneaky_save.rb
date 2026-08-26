# frozen_string_literal: true

module Runway
  module FsCops
    # This cop checks for the use of `sneaky_save` method in models.
    # It will raise a custom message suggesting to use `update_columns` or `update_all` instead.
    class AvoidSneakySave < RuboCop::Cop::Base
      MSG = 'The %<method>s is deprecated in Rails 7. Use .save(validate: false) to skip validations or use update_columns or update_all to skip the validation and callbacks'.freeze

      def on_send(node)
        return unless node.method?(:sneaky_save) || node.method?(:sneaky_save!)

        add_offense(node, message: format(MSG, method: node.method_name.to_s))
      end
    end
  end
end
