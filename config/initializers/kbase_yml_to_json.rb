# frozen_string_literal: true

# This initializer is used to convert the kbase and support yml files to json
# and save them in the public/javascripts/support folder
if EnvHelper.dev_or_test?
  class KbaseYmlToJson
    def self.run
      # generate and save the public/javascripts/support/kbase-urls.js file
      # @example:
      # window.kbaseData = {
      #   "email_configs": {
      #     "custom_mailbox": {
      #       "gmail": {
      #         "url": "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
      #       }
      #     }
      #   }
      # }
      system <<~RUBY
        ruby -ryaml -rjson -e '
          puts "window.kbaseData = " + JSON.pretty_generate(YAML.load_file("config/freshservice/kbase.yml")["support_articles"])
        ' > public/javascripts/support/kbase-urls.js
      RUBY

      # we cannot take tha same approach for support.yml as it is symlinked on a per-environment basis
      # asset compilation is triggered on a per-environment basis, and we cannot have a single file for all environments
      # so we will not generate the json file for support.yml
    end
  end

  Rails.application.config.after_initialize do
    require 'listen'

    # listen to the config/freshservice folder for changes to the yml files
    # and run the KbaseYmlToJson.run method to regenerate the json files
    Listen.to(Rails.root.join('config/freshservice'), only: /kbase\.yml$/) do |_modified, _added, _removed|
      KbaseYmlToJson.run
    end.start
  end

  # run once always on startup
  KbaseYmlToJson.run
end
