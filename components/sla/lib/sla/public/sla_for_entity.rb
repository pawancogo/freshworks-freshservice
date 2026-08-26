# frozen_string_literal: true
# this module is like a blueprint which entity can include and use as needed.
module Sla
  module Public
    module SlaForEntity
      extend ActiveSupport::Concern

      included do
        class_attribute :sla_service_class
      end

      module ClassMethods
        def handle_sla_operations(service_class:)
          before_create :set_sla_policy, if: :compute_sla_policy?
          before_update :set_sla_policy, if: :compute_sla_policy?
          before_create :update_due_by, if: :update_due_by?
          before_update :update_due_by, if: :update_due_by?
          before_save :update_resolution_time_by_bhrs, if: :update_resolution_time?
          self.sla_service_class = service_class
        end
      end

      delegate :update_due_by?, to: :sla_service
      delegate :compute_sla_policy?, to: :sla_service
      delegate :update_resolution_time_by_bhrs, to: :sla_service
      delegate :update_resolution_time?, to: :sla_service

      # instance methods
      def set_sla_policy
        return sla_service.set_default_sla_policy unless account.features_included?(:customer_slas)
        new_policy = nil
        sla_service.fetch_sla_policies.each do |policy|
          if policy.matches?(self) # here self refers to the model which includes this module
            new_policy = policy
            break
          end
        end
        new_policy ? sla_service.set_sla_policy(new_policy) : sla_service.set_default_sla_policy
      end

      def update_due_by
        sla_service.calendar_service.execute do
          sla_service.update_due_by
        end
      end

      def sla_service
        @sla_service ||= sla_service_class.new(self)
      end
    end
  end
end
