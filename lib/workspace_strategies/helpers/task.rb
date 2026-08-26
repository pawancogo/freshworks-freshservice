# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Task
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[parent_module_mapping].freeze
      end

      def itsm_parent_module_mapping
        [
      [5, 'Helpdesk::Ticket', :ticket],
      [6, 'Itil::Change', :change],
      [7, 'Itil::Problem', :problem],
      [8, 'Itil::Release', :release],
      [101, 'Freshrelease::Projects', :projects]
        ]
      end

      def msp_parent_module_mapping
        [[5, 'Helpdesk::Ticket', :ticket]]
      end
    end
  end
end
