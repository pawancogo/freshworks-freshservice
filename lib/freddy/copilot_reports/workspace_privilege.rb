# frozen_string_literal: true
module Freddy
  module CopilotReports
    class WorkspacePrivilege
      def initialize(params:)
        @old_abilities = params[:old_abilities]
        @new_abilities = params[:new_abilities]
      end

      def call
        copilot_event_params if freddy_copilot_privilege_changed?
      end

      private

      def copilot_event_params
        {
          current_license: license_created?,
         license_created_at: license_created? ? Time.current : nil,
         license_revoked_at: license_revoked? ? Time.current : nil
       }
      end

      def license_created?
        (@new_abilities - @old_abilities).include?(:freddy_co_pilot)
      end

      def license_revoked?
        (@old_abilities - @new_abilities).include?(:freddy_co_pilot)
      end

      def freddy_copilot_privilege_changed?
        license_created? || license_revoked?
      end
    end
  end
end
