# frozen_string_literal: true

module Itam
  class AssociationDestroyWorker < BaseWorker
    sidekiq_options queue: :itam_associations

    include ::Karafka::Itam::AssociationsHelper

    BATCH_SIZE = 100

    def perform(args)
      args = HashWithIndifferentAccess.new(args)
      @account = Account.current
      set_current_user(args)
      @item_id = args['item_id']
      @archived = args['archived']
      @item_type = args['item_type']
      @archived_obj_id = args['archived_obj_id']
      begin
        destroy_all_associations
        Rails.logger.info "Completed AssociationDestroyWorker for account #{@account.id}, item_type: #{@item_type}, item_id: #{@item_id}"
      rescue => e
        Rails.logger.error "Error in AssociationDestroyWorker for account #{@account.id}, item_type: #{@item_type}, item_id: #{@item_id}: #{e.message}"
        NewRelic::Agent.notice_error(e)
      end
    end

    private

    def destroy_all_associations
      ASSOCIATION_CONFIGS.keys.each do |association_type|
        state = @archived ? :archived : :active
        if association_exists?(association_type, state, entity_name: @item_type, model: model_hash, archived: @archived)
          destroy_associations_for_type(association_type, state)
        end
      end
    end

    def destroy_associations_for_type(association_type, state)
      config = resolved_config(association_type)
      return unless config

      item_type_id = fetch_item_type_id(association_type, state, entity_name: @item_type)
      return unless item_type_id

      model_class = config[:model_class].call
      record_id = state == :active ? @item_id : @archived_obj_id
      associations = model_class.where(
        config[:type_column] => item_type_id,
        config[:id_column] => record_id
      )

      count = associations.count
      Rails.logger.info "Destroying #{count} #{association_type} associations for #{@item_type}:#{@item_id} for the account #{Account.current.id}"

      associations.find_in_batches(batch_size: BATCH_SIZE) do |batch|
        batch.each do |association|
          association.destroy
        rescue => e
          Rails.logger.error "Failed to destroy #{association_type} association #{association.id}: #{e.message}"
        end
      end
    end

    # Construct a minimal model hash for the helper methods
    def model_hash
      { 'id' => @item_id, 'archivedobject_id' => @archived_obj_id }
    end
  end
end
