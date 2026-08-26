# frozen_string_literal: true

module Support::V2::CloudAttachmentHelper
  def integrations
    sanitize_json(gdrive: gdrive_app_configs, dropbox: drop_box_configs,
                  box: box_configs)
  end

  private

  def drop_box_configs
    { path: 'https://www.dropbox.com/static/api/2/dropins.js',
      id: 'dropboxjs',
      key: dropbox_app_key } if installed_apps[:dropbox]
  end

  def gdrive_app_configs
    { path: asset_path('cdn/integrations/google_drive.js'),
      id: installed_apps[:google_drive].configs[:inputs]['client_id'],
      key: installed_apps[:google_drive].configs[:inputs]['api_key'] } if installed_apps[:google_drive]
  end

  def box_configs
    { path: asset_path('cdn/integrations/box_attachment.js') } if installed_apps[:box]
  end
end
