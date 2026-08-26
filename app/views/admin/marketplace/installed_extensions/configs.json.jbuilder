json.configs_page @configs_page
json.configs_url @configs_url
json.configs @configs

json.display_name display_name
json.installation_type params[:installation_type]
json.install_btn install_btn
json.extension_id params[:extension_id]
json.version_id params[:version_id]
json.has_logs has_logs

json.back_url show_admin_marketplace_extensions_path(params['extension_id']) + '?' + index_url_params
json.features @extension['features']