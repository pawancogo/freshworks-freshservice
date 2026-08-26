# frozen_string_literal: true

module Ocs
  module MsTeams
    module DmScopePreview
      module Message
        class UpdateHook < DmScope::Message::UpdateHook
          private

          def template_params
            Channel::DmScopePreview::PreviewTemplateParamsBuilder.new(
              channel_template_params.tap { |hsh| hsh[:error] = params[:error] if params[:error] }
            ).ticket_updated_params
          end
        end
      end
    end
  end
end
