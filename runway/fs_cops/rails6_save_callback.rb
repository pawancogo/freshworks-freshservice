module RuboCop
  module Cop
    # This cop checks for the use of `before_save` or `after_save` with `on: :create` or `on: :update`
    # and enforces the use of `before_create`, `before_update`, `after_create` or `after_update` instead.
    # Also checks for redundant `on` option when using `before_create`, `before_update`, `after_create` or `after_update`.
    class Rails6SaveCallback < Cop
      MSG_CREATE = 'Use `%{type}_create` instead of `%{type}_save` with `on: :create`.'.freeze
      MSG_UPDATE = 'Use `%{type}_update` instead of `%{type}_save` with `on: :update`.'.freeze
      MSG_BOTH = 'Use `%{type}_save` directly instead of specifying both `create` and `update` in `on`.'.freeze
      MSG_REDUNDANT_ON = '`on` option is redundant when using `%{method}`.'.freeze

      def on_send(node)
        return unless node.receiver.nil?
        return unless node.method?(:before_save) || node.method?(:after_save) ||
          node.method?(:after_create) || node.method?(:after_update) || node.method?(:before_create) || node.method?(:before_update)
        return unless node.arguments[1]&.hash_type?

        on_option = node.arguments[1].pairs.find do |pair|
          pair.key.value == :on
        end
        return unless on_option

        if node.method?(:after_create) || node.method?(:after_update) || node.method?(:before_create) || node.method?(:before_update)
          add_offense(node, location: :selector, message: MSG_REDUNDANT_ON % {method: node.method_name.to_s})
        end

        on_values = if on_option.value.array_type?
          on_option.value.values.map(&:value)
        elsif on_option.value.sym_type?
          [on_option.value.value]
        end

        return unless on_values

        type = node.method?(:before_save) ? :before : :after

        if on_values.sort == %i[create update]
          add_offense(node, location: :selector, message: MSG_BOTH % {type: type})
        end

        if on_values.include?(:create)
          add_offense(node, location: :selector, message: MSG_CREATE % {type: type})
        end

        if on_values.include?(:update)
          add_offense(node, location: :selector, message: MSG_UPDATE % {type: type})
        end
      end
    end
  end
end
