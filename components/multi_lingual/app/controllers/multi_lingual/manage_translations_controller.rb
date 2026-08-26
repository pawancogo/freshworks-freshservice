# frozen_string_literal: true
module MultiLingual
  class ManageTranslationsController < MultiLingual::ApplicationController
    include EmberCloudFilesHelper

    skip_before_action :before_load_object, :load_object, :after_load_object, :before_build_object, :build_object, :validate_filter_params, :validate_url_params

    before_action :sanitize_params, :permit_params
    before_action :validate_params, :delegator_validation
    before_action :load_language_mappings_module_data,  except: [:download_master]
    before_action :load_language_mapping, only: [:upload, :download, :delete]
    before_action :remove_existing_attachments, only: [:upload]

    def languages
      options = { view: :language_mapping, root: :translated_languages }
      primary_language = current_account.language
      response = LanguageMappingBlueprint.render_as_hash(@lang_mod_mappings, options)
      response[:translated_languages] += unuploaded_languages
      response[:translated_languages].sort_by { |t| t[:language].downcase }
      response.merge!(base_language: { code: primary_language, language: language_name(primary_language) })
      render_data(response, status: 200)
    end

    def download_master
      download_type = MultiLingual::CommonConstants::MASTER_DOWNLOAD
      download_options = get_download_options(download_type)

      SidekiqWorker.enqueue(DownloadTranslationTemplate, download_options)

      @response_data = { success: true }
      render '/response', status: :accepted
    end

    def upload
      return unless validate_file_processing_status
      add_attachment_language_mapping
      # to handle if language_entity is not created successfully

      upload_options = {
        workspace_id: workspace.display_id,
        module_type: params[cname][:module_type],
        lang_entity_id: @language_mapping_data.id,
        attachments: params[cname][:attachments],
        current_user_id: api_current_user.id
      }

      SidekiqWorker.enqueue(UploadTranslation, upload_options)

      @response_data = { success: true }
      render '/response', status: :accepted
    end

    def download
      download_type = params[cname][:type]
      download_options = get_download_options(download_type)

      SidekiqWorker.enqueue(DownloadTranslationTemplate, download_options)

      @response_data = { success: true }
      render '/response', status: :accepted
    end

    def delete
      delete_options = {
        workspace_id: workspace.display_id,
        module_type: params[cname][:module_type],
        language: params[cname][:language]
      }

      return unless @language_mapping_data.destroy
      SidekiqWorker.enqueue(DeleteTranslationsWorker, delete_options)
      head :no_content
    end

    private

    # initializes a new LanguageMapping object and creates an association with the uploaded attachments.
    def add_attachment_language_mapping
      @language_mapping_data ||= LanguageMapping.new(params[cname].except(:attachments))

      @language_mapping_data.assign_attributes(
        status: UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:processing],
        updated_by: api_current_user.id
      )
      associate_attachments(params[cname][:attachments], false, @language_mapping_data) if @language_mapping_data.save
    end

    # Adds any languages that are supported but not yet uploaded
    def unuploaded_languages
      unuploaded = supported_languages - @lang_mod_mappings.pluck(:language)

      unuploaded.map do |code|
        {
          code: code,
          language: language_name(code)
        }
      end
    end

    def language_name(code)
      Language.by_code(code).name.downcase
    end

    def get_download_options(download_type)
      download_options = {
        workspace_id: workspace.display_id,
        module_type: params[cname][:module_type],
        language: params[cname][:language],
        download_type: download_type,
        current_user_id: api_current_user.id
      }

      download_options
    end

    # Returns the list of supported languages for the current account
    def supported_languages
      current_account.supported_languages
    end

    def validate_file_processing_status
      return true unless @language_mapping_data&.status.eql?(UploadConstants::UPLOAD_FILE_STATUS_BY_KEY[:processing])

      render_request_error(:already_processing, 400, language: language_name(params[cname][:language]))
      false
    end

    def remove_existing_attachments
      return if @language_mapping_data.blank?
      @language_mapping_data.attachments.each do |attachment|
        attachment.destroy
      end
      @language_mapping_data.reload
    end

    def load_language_mapping
      return if @lang_mod_mappings.blank?
      @language_mapping_data = @lang_mod_mappings.find_by(language: params[cname][:language])
      log_and_render_404(:language) unless @language_mapping_data || params[:action] == 'upload'
    end

    def load_language_mappings_module_data
      @lang_mod_mappings = @lang_mod_mappings = workspace.language_mappings.where('module_type = ?', params[cname][:module_type])
      log_and_render_404(params[cname][:module_type]) unless @lang_mod_mappings.present? || %w(upload languages).include?(params[:action])
    end

    def workspace
      Workspace.current
    end

    def validate_params
      validator = ManageTranslationValidation.new(params[cname], params[:action])
      render_errors(validator.errors, validator.error_options) unless validator.valid?
    end

    def delegator_validation
      delegator = ManageTranslationDelegator.new(params[cname])
      render_errors(delegator.errors, delegator.error_options) unless delegator.valid?
    end

    def admin_module
      true
    end

    def permit_params
      params[cname] = params[cname].permit(*accessible_permit_keys)
    end

    def sanitize_params
      params[cname] ||= {}
      params[cname].merge!(workspace_id: params[:workspace_id], module_type: params[:module], language: params[:language])
      params[cname] = params[cname].with_indifferent_access
    end

    def accessible_permit_keys
      permitted_params = MultiLingual::CommonConstants::PERMITTED_PARAMS
      permitted_params.concat(MultiLingual::CommonConstants::UPLOAD_PARAMS) if %w(upload).include?(params[:action])
      permitted_params.concat(MultiLingual::CommonConstants::DOWNLOAD_PARAMS) if %w(download).include?(params[:action])
      permitted_params
    end
  end
end
