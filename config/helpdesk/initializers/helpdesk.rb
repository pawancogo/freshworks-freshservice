module Helpdesk

  def self.prepare(params) 
    if params.is_a?(Hash)
      params.symbolize_keys!
      params.each { |k, v| params[k] = self.prepare(v) }
    end
    return params 
  end
end

YAML.load_file("#{Rails.root}/config/helpdesk.yml").each do |k, v|
  Helpdesk.const_set(k.upcase, Helpdesk::prepare(v))
end

#Loading email credentials
Helpdesk::EMAIL.merge!(Helpdesk::prepare(YAML.load_file(File.join(Rails.root, 'config', 'email.yml'))))

if Helpdesk::EMAIL[:outgoing] && Helpdesk::EMAIL[:outgoing][Rails.env.to_sym]
  ActionMailer::Base.smtp_settings = Helpdesk::EMAIL[:outgoing][Rails.env.to_sym]
end

ATTACHMENT_WHITELIST = YAML::load_file(File.join(Rails.root, 'config', 'attachment_whitelist.yml'))

Rails.application.reloader.to_prepare do
# TODO-RAILS3 Need cross check why these files are added here
# For importing google contacts lazily from delayed jobs and also using rails recipes.
Integrations::GoogleContactsImporter
Integrations::GoogleContactsUtil
Integrations::GoogleAccount
end
#ActiveRecord::Base.default_shard = ActiveRecord::Base.shard_names.first

