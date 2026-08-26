# frozen_string_literal: true
# rubocop:disable Cop/CopDisableFinder, Zeitwerk/Naming
class ItsmWorkspace
  module Callbacks
    extend ActiveSupport::Concern

    included do
      before_update :add_publish_columns
      # Associate to primary entity only if the workspace is not global and single entity mode is enabled
      after_create :associate_to_primary_entity, if: -> { !global_workspace? && account.single_entity_mode? }
      after_commit :disable_survey_toggle, on: :update, unless: -> { ::Workspace.single_workspace_mode }
      after_commit :restricted_workspace_admin_notification, on: :update, if: -> { previous_changes.include?(:restricted) }
      after_commit :move_assets_to_unmanaged, if: -> { previous_changes.include?(:state) && archived? && ::Account.current.features_included?(:cmdb) }
      after_commit :move_assets_to_managed, if: -> { unarchived? && ::Account.current.features_included?(:cmdb) }
      after_commit :move_software_to_primary_workspace, if: -> { ::Account.current.features_included?(:cmdb) && archived? }
      after_commit :update_ws_dashboards, if: -> { archived? }
    end
  end
end
# rubocop:enable Cop/CopDisableFinder, Zeitwerk/Naming