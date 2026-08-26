# frozen_string_literal: true

module OmniAuth
  module Strategies
    class Gmail < OmniAuth::Strategies::OAuth2
      option :name, 'gmail'
      option :authorize_options, [:scope, :access_type, :state, :redirect_uri, :prompt]
      option :default_scope, 'https://mail.google.com https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/userinfo.profile '

      option :client_options, {
        site: 'https://accounts.google.com',
        authorize_url: 'https://accounts.google.com/o/oauth2/auth',
        token_url: 'https://oauth2.googleapis.com/token'
      }

      def authorize_params
        super.tap do |params|
          # uncomment this code when email service team has moved from native SMTP connection through mailbox to new Gmail APIs
          # if request.params['origin'].match?(/incoming_only/)
          #   scope = 'https://www.googleapis.com/auth/gmail.readonly'
          # elsif request.params['origin'].match?(/outgoing_only/)
          #   scope = 'https://www.googleapis.com/auth/gmail.send'
          # else
          #   scope = 'https://www.googleapis.com/auth/gmail.readonly https://www.googleapis.com/auth/gmail.send'
          # end

          params['scope'] = options.default_scope # + scope
          params['access_type'] = 'offline' # needed to generate refresh_token
          params['approval_prompt'] = 'force' # for show popup to user for approving permissions required during authorisation
          session['omniauth.state'] = params[:state] if request.params['state']
          # fallback logic in case if request referer is nil
          if request.referer.present?
            referer_uri = URI(request.referer)
            origin = "#{referer_uri.scheme}://#{referer_uri.host}"
          else
            origin = request.params['host']
          end
          session[:return_to] = "#{origin}#{request.params['path']}?scope=#{request.params['scope']}&reply_email=#{request.params['reply_email']}"
        end
      end

      uid { raw_info['id'] || verified_email }

      info do
        prune!({
          name: raw_info['name'],
          email: verified_email,
          first_name: raw_info['given_name'],
          last_name: raw_info['family_name'],
          image: raw_info['picture']
        })
      end

      extra do
        hash = {}
        hash[:raw_info] = raw_info unless skip_info?
        prune! hash
      end

      def raw_info
        # {"id"=>"109293672601996696066", "email"=>"admin@freshbugs.com", "verified_email"=>true, "name"=>"admin admin", "given_name"=>"admin", "family_name"=>"admin", "picture"=>"https://lh3.googleusercontent.com/a-/AOh14GgcDqNc4dOTfEn-D2gpP467OBs-mI3jmaSgC1Daww", "locale"=>"en", "hd"=>"freshbugs.com"}
        @raw_info ||= access_token.get('https://www.googleapis.com/oauth2/v1/userinfo').parsed
      end

      private

      def callback_url
        options[:redirect_uri] || "#{full_host}#{script_name}#{callback_path}"
      end

      def request_has_approval_prompt
        request.env && request.params && request.params['approval_prompt']
      end

      def prune!(hash)
        hash.delete_if do |_, value|
          prune!(value) if value.is_a?(Hash)
          value.nil? || (value.respond_to?(:empty?) && value.empty?)
        end
      end

      def verified_email
        raw_info['verified_email'] ? raw_info['email'] : nil
      end
    end
  end
end
