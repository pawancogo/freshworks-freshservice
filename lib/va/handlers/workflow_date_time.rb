# frozen_string_literal: true
module Va
  module Handlers
    class WorkflowDateTime < Va::Handlers::DateTime
      private

      def is(evaluate_on_value)
        return false if date_value(evaluate_on_value).nil?
        date_value(evaluate_on_value) == wf_date_value
      end

      def less_than(evaluate_on_value)
        return false if date_value(evaluate_on_value).nil?
        date_value(evaluate_on_value) > wf_date_value
      end

      def greater_than(evaluate_on_value)
        return false if date_value(evaluate_on_value).nil?
        date_value(evaluate_on_value) < wf_date_value
      end

      def greater_than_or_eql(evaluate_on_value)
        return false if date_value(evaluate_on_value).nil?
        date_value(evaluate_on_value) <= wf_date_value
      end

      def less_than_or_eql(evaluate_on_value)
        return false if date_value(evaluate_on_value).nil?
        date_value(evaluate_on_value) >= wf_date_value
      end

      def is_empty(evaluate_on_value)
        evaluate_on_value.blank?
      end

      def is_not_empty(evaluate_on_value)
        evaluate_on_value.present?
      end

      def wf_date_value
        value.to_i.hours.ago.to_fs(:db)
      end
    end
  end
end
