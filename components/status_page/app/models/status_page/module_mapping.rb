# frozen_string_literal: true

module StatusPage
  class ModuleMapping < ApplicationRecord
    self.table_name = 'status_page_module_mappings'
    self.primary_key = :id

    belongs_to_account
    belongs_to :module, polymorphic: true, inverse_of: :status_page_module_mappings
    enum module_type: Constants::MODULE_TYPES

    validates :account_id, :status_page_id, :module_id, :disruption_id, :module_type, presence: true
    handle_record_not_unique(
      index: 'index_sp_module_mappings_on_acc_id_module_type_module_id_sp_id', message: { status_page_id: I18n.t('ticket.status_page.already_published') }
    )

    # TODO: Remove this callback later when the dependency on status_page_ref_id is removed
    after_commit :sync_status_page_ref_id

    private

    def sync_status_page_ref_id
      source = self.module

      if destroyed?
        # On destroy: only update if the deleted incident was the current one
        return unless source.status_page_ref_id == disruption_id
        next_disruption_id = source.status_page_module_mappings.order(:id).limit(1).pick(:disruption_id)
        source.update(status_page_ref_id: next_disruption_id)
      elsif previous_changes.key?('disruption_id')
        # On update: only update if the old disruption_id was the current one
        old_disruption_id, new_disruption_id = saved_change_to_disruption_id
        return unless source.status_page_ref_id == old_disruption_id
        source.update(status_page_ref_id: new_disruption_id)
      # :nocov:
      else
        # TODO: Remove this else block later. Not reachable code.
        # The create flow is already covered by the if-else block above.
        # On create: only set when first incident (status_page_ref_id is nil)
        return unless source.status_page_ref_id.nil?
        source.update(status_page_ref_id: disruption_id)
      end
      # :nocov:
    end
  end
end
