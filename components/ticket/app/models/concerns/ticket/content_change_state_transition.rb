# frozen_string_literal: true
module Ticket
  module ContentChangeStateTransition
    extend ActiveSupport::Concern

    included do
      before_update :update_state_on_content_change, unless: -> { will_save_change_to_state? || via_ws_migration_tool? }
    end

    module ClassMethods
      def auto_transition_on_content_change(target_state: :draft, content_attributes: [])
        # Store configuration as class attributes
        class_attribute :content_transition_target_state, :content_transition_attributes
        self.content_transition_target_state = target_state
        self.content_transition_attributes = content_attributes
      end
    end

    private

    # Enhanced auto-transition logic: Move to target state when content changes
    def update_state_on_content_change
      # Auto-transition: Any state → target state when content changes
      return unless content_attributes_changed_for_transition?
      self.state = content_transition_target_state
    end

    def content_attributes_changed_for_transition?
      # Check if any of the configured content attributes have changed
      content_transition_attributes.any? { |attr| will_save_change_to_attribute?(attr) } ||
      (respond_to?(:content_html_changed?) && content_html_changed?)
    end

    # Alias for backward compatibility
    def content_attributes_changed?
      content_attributes_changed_for_transition?
    end
  end
end
