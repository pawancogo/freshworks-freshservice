# frozen_string_literal: true

require 'zip'

module Scripts
  # Service class for executing the FS Bot scripts
  # some of the methods are documented to return void, not because they don't return anything,
  # but because they are called in a chain and the return value is not used
  class FsBotService
    attr_reader :args

    # Initialize the service with the arguments
    #
    # @param args [Hash] The arguments for the script
    # @option args [String] :file S3 File path to the script to execute
    # @option args [Integer] :display_id The display ID of the service item raised in fsdevops
    # @option args [String] :requester_id Email ID of the requester who raised the service item
    # @option args [Boolean] :automation Indicate Whether the script is triggered from automation.
    # @option args [Hash] :custom_fields The custom fields of the service item raised as a hash
    def initialize(args)
      @args = args.with_indifferent_access
    end

    # Fetches the script from S3 and executes it and gets the result hash
    # If the script is triggered from automation, the result hash will be returned
    # otherwise the result hash is merged with the args hash and the note is added to the ticket
    # and the ticket is closed
    #
    # @return [void] The result hash
    def execute
      result = execute_script if args[:automation] || validate_account_information

      return result if args[:automation]

      args.merge!(result) if result.is_a?(Hash)
      add_note_on_ticket
      close_ticket
    rescue => e
      handle_error(e)
    end

    private

    def execute_script
      script_content = CloudAdapter::Storage.read(args['file'], AppConfig[:fsbot][:bucket], { region: PodConfig['GLOBAL_REGION'] })
      script_class = Class.new
      script_class.class_eval(script_content)

      execution_class = args['file'].split('/').last.gsub('.rb', '').camelize
      script_class.const_get(execution_class).run_script(args)
    end

    # Handles the error and adds a note to the ticket
    #
    # @param error [StandardError] The error to handle
    # @return [void]
    def handle_error(error)
      Rails.logger.error("FSBot error in ticket ##{args['display_id']}: #{error.message}")
      NewRelic::Agent.notice_error(error)
      return if args[:automation]
      args[:message] = "Script execution failed with error: #{error.message}"
      add_note_on_ticket
    end

    # Adds a note to the Devops ticket via the Freshservice API
    # attachments are supported, if the script returns files via the `files` key on the `@args` hash
    #
    # @return [void]
    def add_note_on_ticket
      body_hash = { body: args[:message], private: false }
      request_options = {
        basic_auth: { username: AppConfig[:fsbot][:api_key] },
        headers: { 'Content-Type' => 'application/json' },
        body: body_hash.to_json
      }

      if args[:files].present?
        prepare_zip
        body_hash[:attachments] = args[:zip].map { |file_path| File.open(file_path, 'rb') }
        request_options[:headers] = {}  # Let HTTParty set multipart headers automatically
        request_options[:body] = body_hash  # Send as hash for multipart, not JSON
      end

      create_note_on_ticket(request_options)
      delete_files if args[:files].present?
    end

    # move this to a proxy, preferably Freshservice Proxy once it's available
    # via the FS SDK
    def create_note_on_ticket(request_options)
      HTTParty.post(
        "https://#{args['devops_account']}/api/v2/tickets/#{args['display_id']}/notes",
        request_options
      )
    end

    # Closes the Devops ticket via the Freshservice API
    #
    # @return [void]
    def close_ticket
      # move this to a proxy, preferably Freshservice Proxy once it's available
      # via the FS SDK
      HTTParty.put(
        "https://#{args['devops_account']}/api/v2/tickets/#{args['display_id']}",
        basic_auth: { username: AppConfig[:fsbot][:api_key] },
        headers: { 'Content-Type' => 'application/json' },
        body: { status: ::Ticket::TicketField::TicketStatus::CLOSED }.to_json
      )
    end

    # Validates the account information provided on the service ticket
    #
    # @return [Boolean]
    def validate_account_information
      if domain_confirmation_required?
        shardmapping = ShardMapping.fetch_by_domain(args['custom_fields']['account_domain'].strip)
        unless valid_account_ids_and_domain?(shardmapping)
          args[:message] = 'Mismatch in account IDs and domain provided, Please check the account ID and domain provided.'
          return false
        end
        return validate_account_id(shardmapping: shardmapping)
      elsif args['custom_fields']['account_id']
        return validate_account_id
      elsif args['custom_fields']['account_ids']
        return validate_account_ids
      elsif args['custom_fields']['source_account_id']
        return validate_source_account_id
      end
      return true
    rescue
      args[:message] = 'Error in validating account information'
      return false
    end

    # Checks if the domain confirmation is required
    #
    # @return [Boolean]
    def domain_confirmation_required?
      args['custom_fields']['account_id'] && args['custom_fields']['confirm_account_id'] &&
        args['custom_fields']['account_domain']
    rescue
      false
    end

    # Validates the account ID against the domain provided on the service ticket
    #
    # @param shardmapping [ShardMapping]
    # @return [Boolean]
    def valid_account_ids_and_domain?(shardmapping)
      args['custom_fields']['account_id'].to_i == args['custom_fields']['confirm_account_id'].to_i &&
      shardmapping && shardmapping.account_id == args['custom_fields']['account_id'].to_i
    end

    # Validates the account ID
    #
    # @param shardmapping [ShardMapping]
    # @param account_id [Integer]
    # @return [Boolean]
    def validate_account_id(account_id: args['custom_fields']['account_id'].to_i, shardmapping: nil)
      shardmapping ||= ShardMapping.fetch_by_account_id(account_id)
      unless shardmapping
        args[:message] = "Account ID #{account_id} not found, Please check the account ID provided."
        return false
      end

      validate_account_on_shard(account_id: account_id, shardmapping: shardmapping)
    end

    # Validates the account
    # MSP accounts aren't supported yet
    #
    # @param account_id [Integer]
    # @param shardmapping [ShardMapping]
    # @return [Boolean]
    def validate_account_on_shard(account_id:, shardmapping:)
      Sharding.run_on_shard(shardmapping.shard_name) do
        account = Account.fetch_by_id(account_id).make_current
        if account.msp?
          args[:message] = 'MSP Account is not supported yet'
          return false
        end
      end
      true
    end

    # Validates for multiple account IDs
    #
    # @return [Boolean]
    def validate_account_ids
      account_ids = args['custom_fields']['account_ids'].split(',') rescue false
      return false unless account_ids

      account_ids.each do |account_id|
        return false unless validate_account_id(account_id: account_id.to_i)
      end
      true
    end

    # Validates for source_account_id
    #
    # @return [Boolean]
    def validate_source_account_id
      validate_account_id(account_id: args['custom_fields']['source_account_id'])
    end

    # Prepares the zip file and assigns it to the args
    # file name is generated from the subject of the service ticket
    #
    # @return [void]
    def prepare_zip
      subject = args['subject'] || 'attachment'
      zipfilename = subject.tr(' ', '_')
      zip_path = Rails.root.join('tmp', "#{zipfilename}.zip").to_path

      Zip::File.open(zip_path, Zip::File::CREATE) do |zipfile|
        args[:files].each { |file| zipfile.add(File.basename(file), file) { proc { true } } }
        zipfile.close
      end
      args[:zip] = [zip_path]
    end

    # Deletes the files and the zip file after the note is added to the ticket
    #
    # @return [void]
    def delete_files
      (args[:files] + args[:zip]).each { |f| FileUtils.rm_f f }
    end
  end
end
