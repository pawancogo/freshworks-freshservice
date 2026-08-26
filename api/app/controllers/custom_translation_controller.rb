# frozen_string_literal: true

class CustomTranslationController < ApiApplicationController
  include DefaultLocaleConcern
  include ActionController::DataStreaming

  skip_before_action :before_load_object, :load_object, :after_load_object, :check_params, :validate_params, 
    :sanitize_params, :before_build_object, :build_object, :validate_filter_params, :validate_url_params

  before_action :check_pirate_language, only: [:primary_language]
  after_action :update_account_data_version, only: [:upload, :primary_language]

  def translated_languages
    @response_data = CustomTranslate.translated_languages
    render '/response'
  end

  def download_default
    send_data CustomTranslate.generate_yml, filename: "translation.yml", type: :yaml
  end

  def upload
    old_record = Itil::Attachment.translation_for(params[:lang])
    field_value = CustomTranslate.convert_to_string_io(params[:file].tempfile, params[:lang])

    if old_record
      old_record.update({
        content: field_value, content_file_name: params[:file].original_filename
      })
    else
      attachment_record = current_account.itil_attachments.custom_translations.new({
        content: field_value, content_file_name: params[:file].original_filename,
        description: params[:lang], attachable_id: current_account.id
      })
      attachment_record.save!
    end

    CustomTranslate.clear_cache(params[:lang])
    CustomTranslate.enable! unless CustomTranslate.enabled?
    render_data({success: true})

  rescue Psych::SyntaxError, ArgumentError
    render_service_errors(I18n.t('js_translations.custom_translation.format_error'), 422)
  rescue
    render_request_error(:opertion_failure.to_s.titleize, :bad_request)
  end

  def primary_language
    custom_yml = CustomTranslate.convert_to_string_io({"module_names" => params_hash(params[:custom_translation][:module_names])}, params[:custom_translation][:lang])
    old_record = Itil::Attachment.translation_for(params[:custom_translation][:lang])
    filename = "translations_#{current_account.id}_#{params[:custom_translation][:lang]}.yml"
    if old_record
      old_record.update({
        content: custom_yml, content_file_name: filename
      })
    else
      attachment_record = current_account.itil_attachments.custom_translations.new({
        content: custom_yml, content_file_name: filename,
        description: params[:custom_translation][:lang], attachable_id: current_account.id
      })
      attachment_record.save!
    end

    CustomTranslate.clear_cache(params[:custom_translation][:lang])
    CustomTranslate.enable! unless CustomTranslate.enabled?

    head :ok
  end

  def manage
    attachment_record = Itil::Attachment.translation_for(params[:lang])
    if attachment_record
      @response_data = {
        yml_file: attachment_record['content_file_name'], 
        created_at: formated_date(attachment_record.created_at,{ include_year: true}) 
      }
      render '/response'
    else
      @response_data = { yml_file: attachment_record }
      render '/response'
    end
  end

  def reset
    CustomTranslate.destroy_for(params[:lang])
    CustomTranslate.clear_cache(params[:lang])
    CustomTranslate.disable! unless current_account.itil_attachments.custom_translations.exists?
    render_data({success: true})
  end

  def download
    attachment_record = Itil::Attachment.translation_for(params[:lang])
    send_data CustomTranslate.read_s3_yml_file(attachment_record), filename: attachment_record['content_file_name'], type: :yaml
  end

  private

  def check_pirate_language
    render_request_error(:require_feature, 403, feature: "Pirate Language") unless current_account.pirate_language?
  end

  def valid_content_type?
    super || request.content_mime_type.ref.eql?(:multipart_form)
  end

  def feature_name
    :multi_language
  end

  def update_account_data_version
    DataVersion::Account.reset_field_versions(account_id: current_account.id)
  end
end
