# frozen_string_literal: true

module ItilWebhook
  class ApplicationController < ApiApplicationController
    private

    def engine_url_for
      itil_webhook_engine.url_for(only_path: false)
    end
  end
end
