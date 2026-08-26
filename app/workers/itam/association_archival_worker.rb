# frozen_string_literal: true

module Itam
  class AssociationArchivalWorker < BaseWorker
    sidekiq_options queue: :itam_associations

    include ::Karafka::Itam::AssociationsHelper

    BATCH_SIZE = 100

    def perform(args)
      args = HashWithIndifferentAccess.new(args)
      @account = Account.current
      set_current_user(args)
      @item_id = args['item_id']
      @item_type = args['item_type']
      @archived_obj_id = args['archived_obj_id']

      begin
        archive_all_associations
        Rails.logger.info "Completed AssociationArchivalWorker for account #{@account.id}, item_type: #{@item_type}, item_id: #{@item_id}"
      rescue => e
        Rails.logger.error "Error in AssociationArchivalWorker for account #{@account.id}, item_type: #{@item_type}, item_id: #{@item_id}: #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end

    private

    def archive_all_associations
      ASSOCIATION_CONFIGS.keys.each do |association_type|
        if association_exists?(association_type, :active, entity_name: @item_type, model: model_hash)
          archive_associations_for_type(association_type)
        end
      end
    end

    def archive_associations_for_type(association_type)
      config = resolved_config(association_type)
      return unless config

      active_item_type_id = fetch_item_type_id(association_type, :active, entity_name: @item_type)
      archived_item_type_id = fetch_item_type_id(association_type, :archived, entity_name: @item_type)
      return unless active_item_type_id && archived_item_type_id

      model_class = config[:model_class].call
      type_column = config[:type_column]
      id_column = config[:id_column]

      associations = model_class.where(
        type_column => active_item_type_id,
        id_column => @item_id
      )

      count = associations.count
      Rails.logger.info "Archiving #{count} #{association_type} associations for #{@item_type}:#{@item_id} to archived_obj_id:#{@archived_obj_id} for account #{Account.current.id}"

      associations.find_in_batches(batch_size: BATCH_SIZE) do |batch|
        batch.each do |association|
          archive_single_association(association, type_column, id_column, archived_item_type_id)
        end
      end
    end

    def archive_single_association(association, type_column, id_column, archived_item_type_id)
      # Capture all attributes from the original record
      attributes = association.attributes.except('id', 'created_at', 'updated_at')
      
      # Update the type and id to archived values
      attributes[type_column.to_s] = archived_item_type_id
      attributes[id_column.to_s] = @archived_obj_id

      begin
        ActiveRecord::Base.transaction do
          # Destroy the original association
          association.destroy

          # Create the new archived association
          association.class.create!(attributes)
        end
      rescue => e
        Rails.logger.error "Failed to archive #{association.class.name} id:#{association.id} for account #{Account.current.id}: #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end

    # Construct a minimal model hash for the helper methods
    def model_hash
      # update here to archived object id after checking with Zakir
      { 'id' => @item_id, 'archivedobject_id' => @archived_obj_id }
    end
  end
end
