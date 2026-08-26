# frozen_string_literal: true

module Freshservice
  module Support
    # This module provides methods to fetch support configs from the freshservice_support.yml
    #
    #
    # Example usage:
    #   Freshservice::Support.email
    #   Freshservice::Support.url

    # On the frontend, these properties are shared via the `account_attributes` global varible
    # refer to `application_helper.rb#get_account_attributes` for specifics
    # any new property added here, if required on the FE,
    # needs to be added to the `account_attributes` hash in `application_helper.rb#get_account_attributes`
    extend self

    # Fetch the support email address
    # @return [String] The support email address
    # @example
    #   support@example.com
    # @note
    #   by default it will try to fetch the email for the current account mode
    #   if the current account mode is not found, it will fallback to the default email
    # @example
    #   Account.current.mode
    #   # => "msp"
    #   Freshservice::Support.email
    #   # => "support@msp.example.com"
    def email(account = Account.current)
      mode = account&.mode
      yml['email'].fetch(mode, yml['email']['default'])
    end

    # Fetch the support URL
    # @return [String] The support URL
    # @example
    #   https://support.example.com
    # @note
    #   by default it will try to fetch the support url for the current account mode
    #   if the current account mode is not found, it will fallback to the default support url
    # @example
    #   Account.current.mode
    #   # => "msp"
    #   Freshservice::Support.url
    #   # => "https://msp.support.example.com"
    def url(account = Account.current)
      mode = account&.mode
      yml['url'].fetch(mode, yml['url']['default'])
    end

    # Fetch the support name
    # @return [String] The support name
    # @example
    #   "Freshservice"
    # @note
    #   by default it will try to fetch the support name for the current account mode
    #   if the current account mode is not found, it will fallback to the default support name
    # @example
    #   Account.current.mode
    #   # => "msp"
    #   Freshservice::Support.support_name
    #   # => "Freshservice for MSPs"
    def support_name(account = Account.current)
      mode = account&.mode
      yml['name'].fetch(mode, yml['name']['default'])
    end

    private

    # Load the freshservice_support.yml file
    # @return [Hash] The parsed YAML content
    # @raise [Errno::ENOENT] If the file is not found
    # @raise [Psych::SyntaxError] If the YAML file is not valid
    # @example
    #   Freshservice::Support.yml
    #   # => {
    #         "email": {
    #           "default": "support@example.com",
    #           "msp": "support@msp.example.com"
    #         },
    #         "url": {
    #           "default": "https://support.example.com",
    #           "msp": "https://msp.support.example.com"
    #         }
    #       }
    def yml
      @yml ||= YAML.safe_load(File.read(Rails.root.join('config/freshservice/support.yml')))
    end
  end
end
