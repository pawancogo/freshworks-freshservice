# frozen_string_literal: true

module Catalog
  class UpdatePreview < BaseWorker
    include ::DocumentGenerator::Ticket::CommonMethods
    sidekiq_options queue: :document_generator

    def perform(params)
      requested_item_id = params[:requested_item_id]
      account_id = Account.current.id

      lock_key = Redis::RedisKeys::DOCUMENT_GENERATION % {
        account_id: account_id,
        requested_item_id: requested_item_id
      }

      begin
        BaseRedis.with_lock(lock_key, 10.minutes) do
          execute_update_logic(params)
        end
      rescue BaseRedis::LockAcquiredError
        context = "UPDATE-PREVIEW-LOCKED item:#{requested_item_id}"
        Rails.logger.warn(context)
        error = Result::Error.new(code: :another_generation_in_progress)
        store_error_in_redis(params[:preview_code], error) if params[:preview_code].present?
        raise error
      rescue Result::Error => e
        if e.code == :previous_signature_cancellation_failed
          context = "UPDATE-PREVIEW-PREVIOUS-SIGNATURE-CANCELLATION-FAILED item:#{requested_item_id}"
          Rails.logger.warn(context)
          store_error_in_redis(params[:preview_code], e) if params[:preview_code].present?
        end
        raise e
      end
    end

    private

    def store_error_in_redis(preview_code, error)
      error_response = {
        status: ::DocumentGenerator::Constants::FAILED,
        error_code: error.code.to_s,
      }
      BaseRedis.set_key_and_expiry(preview_code, error_response.to_json)
    end

    def execute_update_logic(params)
      if params[:user_id].present?
        user = User.find_by(id: params[:user_id])
        I18n.locale = (user and user.language) ? user.language : Account.current.language
      end
      set_current_user(params)
      requested_item = Account.current.requested_catalog_items.find_by(id: params[:requested_item_id])
      document_resolve_and_generate(requested_item, params[:resolved_properties], params[:preview_code], template_key: params[:template_key])

      return if params[:signature_meta].blank?

      requested_doc = requested_item.active_requested_document
      requested_doc.add_signature_meta(signatures: ::DocumentGenerator::SignatureUtils.build_signature_meta(requested_doc, params[:signature_meta]))
      requested_doc.assign_page_layout_and_coordinate_system_from_template!
      requested_doc.save!
    end
  end
end
