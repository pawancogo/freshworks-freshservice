# frozen_string_literal: true
module ServiceBot
  module Collaboration
    module GetThreadsReconcilation

      def data_reconcilation(collab_threads, collab_entries)
        channel_collab_entry_group_ids = collab_threads.map { |thread| group_id(thread).to_i }.uniq
        db_collab_group_ids = collab_entries.map(&:group_id)
        stale_group_ids = db_collab_group_ids - channel_collab_entry_group_ids
        collab_entries.where(group_id: stale_group_ids).destroy_all
        collab_data = collab_entries.pluck(:group_id, :created_by).to_h
        new_collab_entry_group_ids = channel_collab_entry_group_ids - db_collab_group_ids
        new_collab_entry_group_ids.each do |collab_entry_group_id|
          new_collab_entry = Itil::Collab.new(context: context_item, created_by: 0, channel: @tool, account_id: @account.id, group_id: collab_entry_group_id)
          new_collab_entry.save
          collab_data[collab_entry_group_id] = 0
        end
        render_threads_data(collab_threads, collab_data)
      end

      private

      def render_threads_data(collab_threads, collab_data)
        collab_threads.map do |thread|
          ServiceBot::Collaboration::CollabThreadBlueprint.render_as_hash(thread, view: :thread_notification, created_by: collab_data[group_id(thread).to_i])
        end
      end

      def group_id(thread)
        thread.dig(ServiceBot::Collaboration::Constants::RESPONSE_CONVERSATION, ServiceBot::Collaboration::Constants::RESPONSE_GROUP_ID)
      end
    end
  end
end
