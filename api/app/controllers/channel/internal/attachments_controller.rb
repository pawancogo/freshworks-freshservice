# frozen_string_literal: true

module Channel
  module Internal
    class AttachmentsController < ApiApplicationController
      include Channel::Internal::InternalServicesConcern
      before_action :require_feature
      before_action :validate_associate_params, only: [:associate]
      before_action :validate_filter_params, only: [:index, :destroy]
      before_action :validate_update_and_delete_params, only: [:update_and_delete_associations]
      before_action :load_objects, only: [:index, :associate, :destroy]
      before_action :validate_all_ids_found, only: [:associate]
      before_action :load_and_validate_update_and_delete_objects, only: [:update_and_delete_associations]
      before_action :validate_clone_params, only: [:clone]
      skip_before_action :load_object, only: [:associate, :destroy, :update_and_delete_associations, :clone]

      def index
        super
        @response_data = Helpdesk::AttachmentBlueprint.render_as_json(@items, view: :private_api, root: :attachments)
        render '/response'
      end

      def show
        @response_data = Helpdesk::AttachmentBlueprint.render_as_json(@item, view: :private_api, root: :attachment)
        render '/response'
      end

      def associate
        if @items.present?
          associate_attachments(@items, params[:attachable_type], params[:attachable_id])
          items = scoper.where(id: @items.ids)
          @response_data = Helpdesk::AttachmentBlueprint.render_as_json(items, view: :private_api, root: :attachments)
          render '/response'
        else
          render_request_error(:items_not_found, 404)
        end
      end

      def destroy
        @items.each(&:destroy)
      end

      def update_and_delete_associations
        ActiveRecord::Base.transaction do
          apply_associate_attachments
          apply_delete_attachments
          if @items_to_associate.present?
            items = scoper.where(id: @items_to_associate.ids)
            @response_data = Helpdesk::AttachmentBlueprint.render_as_json(items, view: :private_api, root: :attachments)
          else
            @response_data = { success: true }
          end
          render '/response'
        end
      rescue StandardError => e
        # Transaction automatically rolls back when exception is raised
        Rails.logger.error("Error in update_and_delete_associations: #{e.class} - #{e.message}\n#{e.backtrace.join("\n")}")
        render_request_error(:opertion_failure, 400)
      end

      def clone
        cloned_ids = clone_attachments
        @response_data = { attachment_ids: cloned_ids }
        render '/response'
      end

      private

      def load_objects
        @items = load_attachments_by_ids(params[:ids], standalone: current_action?('associate'))
      end

      def scoper
        Account.current.itil_attachments
      end

      def require_feature
        render_request_error(:require_feature, 403) if !Account.current.features_included?(:journeys)
      end

      def validate_filter_params
        render_error_and_return(:blank_attachment_ids, :bad_request) if params[:ids].blank?
      end

      def validate_associate_params
        validate_filter_params
        render_error_and_return(:blank_attachable_details, :bad_request) if params[:attachable_id].blank? || params[:attachable_type].blank?
      end

      def validate_all_ids_found
        validate_ids_found(params[:ids], @items)
      end

      def validate_update_and_delete_params
        ids_to_associate_present = params[:ids_to_associate].present?
        ids_to_delete_present = params[:ids_to_delete].present?

        return render_error_and_return(:blank_attachment_ids, :bad_request) unless ids_to_associate_present || ids_to_delete_present

        return unless ids_to_associate_present

        render_error_and_return(:blank_attachable_details, :bad_request) if params[:attachable_id].blank? || params[:attachable_type].blank?
      end

      def load_and_validate_update_and_delete_objects
        # Load and validate standalone attachments for association
        @items_to_associate = load_attachments_by_ids(params[:ids_to_associate], standalone: false, validate: true) if params[:ids_to_associate].present?

        # Load and validate attachments for deletion
        @items_to_delete = load_attachments_by_ids(params[:ids_to_delete], standalone: false, validate: true) if params[:ids_to_delete].present?
      end

      def apply_associate_attachments
        return if @items_to_associate.blank?

        expected_count = @items_to_associate.count
        updated_count = associate_attachments(@items_to_associate, params[:attachable_type], params[:attachable_id])
        raise ActiveRecord::RecordNotSaved, "Failed to associate attachments: expected #{expected_count}, updated #{updated_count}" if updated_count != expected_count
      end

      def apply_delete_attachments
        @items_to_delete.each(&:destroy!) if @items_to_delete.present?
      end

      def load_attachments_by_ids(ids_param, standalone: false, validate: false)
        requested_ids = ids_param.split(',').reject(&:blank?)
        scope = standalone ? scoper.standalone : scoper
        items = scope.where(id: requested_ids)

        validate_ids_found(ids_param, items) if validate

        items
      end

      def validate_ids_found(ids_param, items)
        requested_ids = ids_param.split(',').reject(&:blank?)
        found_ids = items.map(&:id).map(&:to_s)

        render_request_error(:items_not_found, 404) if requested_ids.count != found_ids.count
      end

      def associate_attachments(items, attachable_type, attachable_id)
        Itil::Attachment.where(id: items.ids).update_all(
          attachable_type: attachable_type,
          attachable_id: attachable_id.to_i,
          updated_at: Time.current
        )
      end

      def validate_clone_params
        ids = params[:attachment_ids]
        return render_request_error(:invalid_request, :bad_request, field: 'attachment_ids') if ids.blank? || !ids.is_a?(Array)
        return render_request_error(:invalid_request, :bad_request, field: 'source_account_id') if params[:source_account_id].blank?
        return render_request_error(:invalid_request, :bad_request, field: 'attachable_id and attachable_type') if params[:attachable_id].blank? || params[:attachable_type].blank?
      end

      def clone_attachments
        source_account_id = params[:source_account_id].to_i
        target_account_id = clone_target_account_id(source_account_id)
        log_clone_target_omitted(source_account_id, target_account_id)

        attachable_id = params[:attachable_id].to_i
        attachable_type = params[:attachable_type].to_s
        source_ids_ordered = params[:attachment_ids].map(&:to_i)
        source_ids_to_fetch = source_ids_ordered.reject(&:zero?).uniq

        execute_clone(
          source_account_id: source_account_id,
          target_account_id: target_account_id,
          attachable_id: attachable_id,
          attachable_type: attachable_type,
          source_ids_ordered: source_ids_ordered,
          source_ids_to_fetch: source_ids_to_fetch
        )
      end

      def execute_clone(source_account_id:, target_account_id:, attachable_id:, attachable_type:, source_ids_ordered:, source_ids_to_fetch:)
        Rails.logger.info("[clone_attachments] source_account_id=#{source_account_id} target_account_id=#{target_account_id} attachable=#{attachable_type}(#{attachable_id}) count=#{source_ids_ordered.size}")

        data_by_id = fetch_source_attachments_bulk(source_account_id, source_ids_to_fetch)
        Rails.logger.info("[clone_attachments] bulk fetched #{data_by_id.size} source attachments")

        create_cloned_attachments_in_target(
          target_account_id: target_account_id,
          attachable_id: attachable_id,
          attachable_type: attachable_type,
          source_ids_ordered: source_ids_ordered,
          data_by_id: data_by_id
        )
      end

      def fetch_source_attachments_bulk(source_account_id, attachment_ids)
        return {} if attachment_ids.blank?

        data_by_id = {}
        Sharding.select_shard_of(source_account_id) do
          account = Account.fetch_by_id(source_account_id)
          account.make_current
          account.itil_attachments.where(id: attachment_ids).find_each do |att|
            data_by_id[att.id] = {
              content_file_name: att.content_file_name,
              content_content_type: att.content_content_type,
              content_file_size: att.content_file_size,
              content_remote_url: att.expiring_url('original', 7.days.to_i)
            }
          end
        end
        data_by_id
      end

      def create_cloned_attachments_in_target(target_account_id:, attachable_id:, attachable_type:, source_ids_ordered:, data_by_id:)
        cloned_ids = []
        Sharding.select_shard_of(target_account_id) do
          Account.fetch_by_id(target_account_id).make_current
          source_ids_ordered.each do |source_id|
            cloned_ids << clone_one_attachment(source_id, data_by_id[source_id], attachable_id: attachable_id, attachable_type: attachable_type)
          end
        end
        cloned_ids
      end

      def clone_target_account_id(source_account_id)
        params[:target_account_id].present? ? params[:target_account_id].to_i : source_account_id
      end

      def log_clone_target_omitted(source_account_id, target_account_id)
        return unless target_account_id == source_account_id && params[:target_account_id].blank?

        Rails.logger.info("[clone_attachments] target_account_id omitted, cloning within source_account_id=#{source_account_id}")
      end

      def clone_one_attachment(source_id, data, attachable_id:, attachable_type:)
        return nil if source_id.blank? || data.blank?

        attachment = build_cloned_attachment(data, attachable_id: attachable_id, attachable_type: attachable_type)
        attachment.save!
        attachment.id
      rescue StandardError => e
        Rails.logger.error("[clone_attachments] Clone failed for source_id=#{source_id}: #{e.message}\n#{e.backtrace.first(5).join("\n")}")
        nil
      end

      def build_cloned_attachment(data, attachable_id:, attachable_type:)
        new_attachment = Itil::Attachment.new(
          account_id: Account.current.id,
          content_file_name: data[:content_file_name],
          content_content_type: data[:content_content_type],
          content_file_size: data[:content_file_size],
          description: 'private',
          attachable_type: attachable_type,
          attachable_id: attachable_id
        )
        new_attachment.skip_virus_detection = true
        new_attachment.skip_file_type_validation = true
        new_attachment.content_remote_url = data[:content_remote_url]
        set_original_filename_for_clone(new_attachment, data[:content_file_name])
        new_attachment
      end

      def set_original_filename_for_clone(attachment, file_name)
        return if file_name.blank?

        queue = attachment.content.queued_for_write
        queue[:original].original_filename = file_name if queue && queue[:original] && queue[:original].respond_to?(:original_filename=)
        attachment.content_file_name = file_name
      end
    end
  end
end
