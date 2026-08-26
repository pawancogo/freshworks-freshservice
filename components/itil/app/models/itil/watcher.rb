# frozen_string_literal: true
module Itil
  class Watcher < ApplicationRecord
    include ::UtilityConcerns::CentralService

    self.table_name = 'itil_watchers'
    self.primary_key = :id

    belongs_to_account

    belongs_to :watchable, polymorphic: true
    belongs_to :user

    validates :user_id, :watchable_id, :watchable_type, presence: true
    handle_record_not_unique(index: 'index_account_id_and_user_id_and_watchable_id_and_type', message: { user_id: :taken })

    # only polymorphic entity(pcr) data will be pushed to central
    central_publishable

    before_commit :generate_event_uuid
    after_commit :update_watcher_es_index

    def system_changes=(value)
      @system_changes = value
    end

    def generate_event_uuid
      watchable.generate_event_id
    end

    private

    def collect_model_changes
      begin
        return if @system_changes
        operation = transaction_include_any_action?([:create]) ? :added : :removed
        @central_changes = {
          watchers: {
            operation => [
              {
                id: user_id,
                name: user.name
              }
            ]
          }
        }
      rescue => e
        NewRelic::Agent.notice_error(e)
        @central_changes = nil
      end
    end

    def central_v2_operation
      :update
    end

    def push_to_central_v2
      collect_model_changes if destroyed?
      watchable.push_association_to_central(@central_changes)
    end

    def push_to_central_v2?
      return false if destroyed_by_association
      !@system_changes
    end

    def update_watcher_es_index
      return if destroyed_by_association
      watchable.update_es_index(true)
    end
  end
end
