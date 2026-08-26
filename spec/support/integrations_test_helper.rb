# frozen_string_literal: true
module IntegrationsTestHelper
  def install_app(app_name, inputs_hash)
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_create).and_return(true))
    @app = FactoryBot.build(:installed_application, 'application_id' => Integrations::Application.find_by(name: app_name).id, 'account_id' => @account.id)
    @app.set_configs(inputs_hash)
    @app.save
  end

  def uninstall_app(app_name)
    allow_any_instance_of(Integrations::InstalledApplication).to(receive(:marketplace_app_delete).and_return(:true))
    @account.installed_applications.with_name(app_name).each { |installed_app| installed_app.destroy }
  end
end
