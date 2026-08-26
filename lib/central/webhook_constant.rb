# frozen_string_literal:true
module Central
  class WebhookConstant
    CONFIG = Psych::load_file(Rails.root.join('config/webhook_central.yml'))[Rails.env].with_indifferent_access
  end
end
