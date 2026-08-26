# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module Template
      # Worker class responsible for converting docx to html.
      # This invoked when params has attachment key.
      class TransformWorker < BaseWorker
        sidekiq_options queue: :pir_custom_template

        def perform(args)
          args = args.deep_symbolize_keys
          set_current_user(args)
          MajorIncident::PostIncidentReport::Template::TransformService.call(args)
        end
      end
    end
  end
end
