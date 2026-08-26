# frozen_string_literal: true

module StatusPage
  module Migrations
    class AccountCreateService < ApplicationService
      include StatusPage::Migrations::Logging

      def initialize(params)
        @params = params
      end

      def call
        log_info("Started for FST account ID: #{params[:fst_account_id]}")
        Sharding.select_latest_shard do
          signup = Signup.new(account_create_params)
          signup.account.signup_details = account_create_params
          signup.save!

          account_id = signup.account.id
          log_info("Account with ID: #{account_id} created for FST account ID: #{params[:fst_account_id]}")
          return account_id
        end
      rescue => e
        log_error("Failed for FST account ID: #{params[:fst_account_id]} due to #{e.message} | #{e.backtrace}")
      end

      private

      attr_reader :params

      def account_create_params
        @account_create_params ||= {
          user_email: params[:user_email],
          user_name: params[:user_name],
          account_name: params[:account_name],
          account_domain: generate_domain,
          account_lang: 'en',
          locale: 'en',
          org_domain: params[:org_domain],
          ws_signup_params: {}
        }
      end

      def generate_domain
        suggested_domain = DomainGenerator.new(params.slice(:user_email, :account_name)).domain
        return suggested_domain.split('.')[0] if suggested_domain.present?

        raise StatusPage::Exceptions::ImportException.new('Domain generation failure')
      end
    end
  end
end
