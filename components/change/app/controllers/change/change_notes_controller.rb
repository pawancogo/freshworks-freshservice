# frozen_string_literal: true
module Change
  class ChangeNotesController < Change::ApplicationController
    include Itil::ApiNotesConcern

    def self.wrap_params
      [:change_note, exclude: [], format: [:json, :multipart_form]].freeze
    end

    wrap_parameters(*wrap_params)

    private

    def private_create_change_note?
      private_note_change? && create? && current_account.portal_config?(:request_for_change) && private_field_allowed?
    end

    def accessible_permit_keys
      fields = super
      fields |= Itil::ApiChildObjectConstants::Notes::PRIVATE if private_create_change_note?
      fields
    end

    def private_field_allowed?
      params.dig(cname, :private) || (current_user.privilege?(:create_changes) || current_user.privilege?(:edit_changes))
    end
  end
end
