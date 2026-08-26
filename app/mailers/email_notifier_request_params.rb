# frozen_string_literal: true
class EmailNotifierRequestParams
  attr_accessor :user, :error_message, :app_name, :s3_file_path, :template, :import_metrics, :installed_application_id,
                :attachment

  def initialize(args)
    @user = User.find_by(id: args[:user_id])
    @error_message = args[:error_message]
    @app_name = args[:app_name]
    @template = args[:template]
    @s3_file_path = args[:s3_file_path]
    @import_metrics = args[:import_metrics]
    @installed_application_id = args[:installed_application_id]
    delete_attachment(args[:attachment_id]) if args[:attachment_id].present?
    @attachment = get_attachment_params if template == '4' && s3_file_path.present?
  end

  def email_params
    params = {
      to: user.email,
      template: template,
      placeholders: {
        account_name: Account.current.name,
        user_name: user.name,
        error: error_message,
        app_name: DevopsPlatform::Public::Constants::DEVOPS_APPS_TO_FRIENDLY_NAME_MAPPING[app_name],
        s3_file_path: get_pre_signed_url(s3_file_path),
        import_metrics: import_metrics,
        recipe_page_link: generate_recipe_list_link
      }
    }.with_indifferent_access
    params.merge!(subject_and_body(params[:template], params[:placeholders]))
    params.merge!(attachments: [attachment]) if attachment.present?
    params
  end

  private

  def get_pre_signed_url(s3_file)
    s3_file.present? ? CloudAdapter::Storage.url_for(s3_file, S3_CONFIG[:bucket], expires_in: 7.days.to_i) : nil
  end

  def subject_and_body(template, placeholders)
    {
      body: VIEW.render(EMAIL_TEMPLATE_MAP[template], template_values: placeholders),
      subject: EMAIL_SUBJECT_MAP[template]
    }.with_indifferent_access
  end

  def delete_attachment(attachment_id)
    attachment = Account.current.attachments.find_by(id: attachment_id)
    attachment.destroy if attachment.present?
  end

  def generate_recipe_list_link
    return nil if installed_application_id.blank?
    "#{Account.current.full_url}/ws/#{Workspace.primary_workspace_display_id}/a/admin/devops_tools/#{installed_application_id}#recipes"
  end

  def get_attachment_params
    attachment_params = {}
    Tempfile.create(['temp_', '.csv']) do |temp_file|
      CloudAdapter::Storage.download_object_to_disk(s3_file_path, S3_CONFIG[:bucket], temp_file)
      temp_file.rewind
      attachment_params = {
        name: s3_file_path.split('/').last,
        content: temp_file.read,
        content_type: 'text/csv'
      }.with_indifferent_access
    end
    attachment_params
  end

  VIEW = ActionView::Base.with_empty_template_cache.new(ActionView::LookupContext.new('app/views/channel/emails'), {}, nil)

  EMAIL_TEMPLATE_MAP = {
    '1': 'recipe_export',
    '2': 'recipe_export_failure',
    '3': 'recipe_import',
    '4': 'recipe_import_partial',
    '5': 'recipe_import_failure'
  }.with_indifferent_access

  EMAIL_SUBJECT_MAP = {
    '1': I18n.t('mailer_notifier.recipe_export_subject'),
    '2': I18n.t('mailer_notifier.recipe_export_failure_subject'),
    '3': I18n.t('mailer_notifier.recipe_import_subject'),
    '4': I18n.t('mailer_notifier.recipe_import_failure_subject'),
    '5': I18n.t('mailer_notifier.recipe_import_total_failure_subject')
  }.with_indifferent_access

  private_constant :VIEW, :EMAIL_SUBJECT_MAP
end
