# frozen_string_literal: true
module Demo
  module RestrictActions
    ALLOWED_ACTIONS ||= YAML::load_file(File.join(Rails.root, 'config', 'demo_allowed_actions.yml')).symbolize_keys!
    ALLOWED_ACTIONS_FOR_PARTNER ||= ALLOWED_ACTIONS[:partners][:controllers]

    def self.included(base)
      base.send :before_action, :restrict_action, if: :can_restrict?
    end

  private

    def restrict_action
      respond_to do |format|
        format.any(:html, :js) do
          restricted_error
        end
        format.json do
          if(api_v2_request?)
            @error = BaseError.new(I18n.t('demo_restricted_action'))
            render '/base_error', status: 403
          else
            render json: {Error: I18n.t('demo_restricted_action')}
          end
        end
      end
    end

    def api_v2_request?
      $infra['API_LAYER']
      # request.path.include?('api/_') || request.path.include?('api/v2')
    end

    def restricted_error
      flash[:error] = I18n.t('demo_restricted_action')
      redirect_to request.headers['HTTP_REFERER']
    end

    def can_restrict?
      demo_account? && restricted_user? && !allowed_action?
    end

    def demo_account?
      Account.current.try(:demo_account?)
    end

    def restricted_user?
      !User.current.try(:demo_account_admin?)
    end

    def allowed_action?
      (request.get? || (ALLOWED_ACTIONS_FOR_PARTNER[controller_path] || []).include?(action_name))
    end
  end
end
