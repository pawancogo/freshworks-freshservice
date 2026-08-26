# frozen_string_literal: true
module Change
  module Search
    module Constants
      CHANGE_MODULES = [
        { class_name: 'Itil::ChangeField', write_name: 'CHANGE_FIELD' },
        { class_name: 'Itil::ChangeWindow', write_name: 'CHANGE_WINDOW' }
      ].deep_freeze

      CHANGE_USER_WRITE = [
        { module: :itil_changes, attribute: :requester },
        { module: :itil_changes, attribute: :change_user_lookup, joins: :additional_data, use_index: :primary, split_class: 'Itil::ChangeAdditionalData', object_id_column: :change_id, split_joins: :change }
      ].deep_freeze

      CHANGE_LOCATION_WRITE = [
        { module: :itil_changes, attribute: :change_location_lookup, joins: :additional_data, use_index: :primary, split_class: 'Itil::ChangeAdditionalData', object_id_column: :change_id, split_joins: :change }
      ].deep_freeze

      CHANGE_DEPARTMENT_WRITE = [
        { module: :itil_changes, attribute: :department },
        { module: :itil_changes, attribute: :change_department_lookup, joins: :additional_data, use_index: :primary, split_class: 'Itil::ChangeAdditionalData', object_id_column: :change_id, split_joins: :change }
      ].deep_freeze

      CHANGE_GROUP_WRITE = [
        { module: :itil_changes, attribute: :group }
      ].deep_freeze

      CHANGE_FIELD_WRITE = [
        { module: :itil_changes }
      ].deep_freeze

      CHANGE_WINDOW_WRITE = [
        { module: :itil_changes, attribute: :change_window }
      ].deep_freeze

      CHANGE_ASSET_WRITE = [
        { module: :itil_changes, attribute: :asset },
        { module: :itil_changes, attribute: :service },
        { module: :itil_changes, attribute: :change_asset_lookup, joins: :additional_data, use_index: :primary, split_class: 'Itil::ChangeAdditionalData', object_id_column: :change_id, split_joins: :change }
      ].deep_freeze

      CHANGE_WORKSPACE_WRITE = [
        { module: :itil_changes, attribute: :workspace }
      ].deep_freeze
    end
  end
end
