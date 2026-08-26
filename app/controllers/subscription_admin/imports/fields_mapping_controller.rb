# frozen_string_literal: true

module SubscriptionAdmin
  module Imports
    class FieldsMappingController < SubscriptionAdmin::ImportsController
      # before_action: :validate_params
      skip_around_action :select_shard

      TICKET_FIELDS_FILES = {fd: 'ticket_fields.xml', zen: 'ticket_fields.json', fs: 'ticket_form_fields'}
      NESTED_FIELD = 'nested_field'
      LOCAL_WS_IMPORTS = %w(ticket note problem release change) # Non-global WS imports excluding Agent+Group

      def validate_alternate_user
        select_account_shard do
          begin
            @current_account ||= set_current_account
            is_agent = @current_account.users.find_by(email: params[:email]).agent.present?
            respond_to do |format|
              if is_agent
                format.html { render partial: 'subscription_admin/imports/fields_mapping_error', locals: { message: 'Alternate User found' } }
              else
                format.html { render partial: 'subscription_admin/imports/fields_mapping_error', locals: { message: 'Alternate User is not an Agent in destination' } }
              end
            end
          rescue
            respond_to do |format|
              format.html { render partial: 'subscription_admin/imports/fields_mapping_error', locals: { message: 'Alternate User missing (or) not an Agent in destination' } }
            end
          end
        end
      end

      def get_workspaces
        select_account_shard do
          begin
            return unless workspace_supported_import?

            @current_account ||= set_current_account
            @local_workspaces = @current_account.workspaces_from_cache.where.not(name: @current_account.global_workspace_from_cache.name)
            respond_to do |format|
              if @local_workspaces.present?
                format.html { render partial: 'subscription_admin/imports/display_workspaces', locals: { workspaces: @local_workspaces } }
              else
                format.html { render partial: 'subscription_admin/imports/display_workspaces', locals: { message: 'No workspace present for the account' } }
              end
            end
          rescue => e
            respond_to do |format|
              format.html { render partial: 'subscription_admin/imports/display_workspaces', locals: { message: e.message } }
            end
          end
        end
      end

      def check_primary_workspace
        select_account_shard do
          @current_account ||= set_current_account
          result = (@current_account.workspaces&.primary_workspace_display_id == params[:selected_ws_id].to_i) rescue false
          respond_to do |format|
            format.json do
              render json: { primary: result }
            end
          end
        end
      end

      [:fd, :zen, :fs].each do |import_type|
        define_method "get_#{import_type}_ticket_fields" do # get_fd_ticket_fields, get_zen_ticket_fields, get_fs_ticket_fields
          select_account_shard do
            @current_account ||= set_current_account
            source_url = params[:url]
            @global_worskapce, @current_context = nil, nil
            @current_context = @current_account.workspaces_from_cache_by_display_ids[params[:selected_ws_id].to_i].make_current if workspace_supported_import?

            source_url += '/' unless source_url.ends_with?('/')
            url, basic_auth_params = fetch_url_with_auth(import_type.to_sym, { source_url: source_url, api_key: params[:api_key], username: params[:user_name] })

            url = URI.parse(url)
            req = Net::HTTP::Get.new(url.request_uri)

            req.basic_auth(*basic_auth_params)

            http = Net::HTTP.new(url.host, url.port)
            # SSL (Secure-Socket-Layer) for secure connection & data protection
            http.use_ssl = true if url.scheme == 'https' # Scheme condition not needed for FD as we're replacing HTTP with HTTPS protocol
            res = http.start { |http| http.request(req) }

            case res
            when Net::HTTPSuccess, Net::HTTPRedirection
              res_body = res.body
              respond_to do |format|
                format.html { render partial: 'subscription_admin/imports/select_form', locals: get_local_params(import_type, res_body) }
              end
            else # Net::HTTP Error
              res_json = JSON.parse(res.body) rescue {} # ['error']['title']
              error_msg = res_json['errors']['message'] rescue "Unable to fetch the #{import_type} ticket fields"
              respond_to do |format|
                format.html { render partial: 'subscription_admin/imports/fields_mapping_error', locals: { message: error_msg } }
              end
            end
          end
        end
      end

      protected

      def get_local_params(import_type, res_body)
        local_params = { type: :custom_field, import_type: import_type, source_fields_mapping: fetch_source_fields_mapping(import_type, res_body), mandatory_ws_fields: {}, destination_ws_fields: {} }
        if workspace_supported_import?
          @global_worskapce = @current_account.global_workspace_from_cache
          # local_params[:mandatory_fields], local_params[:destination_custom_fields] = fetch_required_and_other_fields(@global_worskapce.ticket_fields.all_custom_fields)
          local_params[:mandatory_ws_fields], local_params[:destination_ws_fields] = fetch_required_and_other_fields(@current_context.ticket_fields.all_custom_fields)
          return local_params
        end
        local_params[:mandatory_ws_fields], local_params[:destination_ws_fields] = fetch_required_and_other_fields(@current_account.ticket_fields.all_custom_fields)
        return local_params
      end

      def workspace_supported_import?
        zendesk_import? || freshdesk_import? || (csv_import? && LOCAL_WS_IMPORTS.include?(params[:import_type].to_s))
      end

      def fetch_required_and_other_fields(custom_fields)
        mandatory_fields, destination_custom_fields = [], []
        custom_fields.each do |field|
          mandatory_fields << field.name if field.required
          destination_custom_fields << field.name
          if field.field_type == NESTED_FIELD
            field.nested_fields.each { |nf| destination_custom_fields << nf.name } # Nested fields cannot be mandated
          end
        end
        return mandatory_fields, destination_custom_fields
      end

      def fetch_fs_zen_source_mapping(import_type, res_body)
        source_fields_mapping = {}
        JSON.parse(res_body)['ticket_fields'].each do |tf_hash|
          if import_type == :zen
            next unless Import::Constants::ZD_FS_FIELD_TYPES_MAPPING[tf_hash['type']]

            source_fields_mapping[tf_hash['title']] = tf_hash['id']
          else
            # next if tf_hash['default_field'].to_s == 'true' # since default_field is of class: TrueClass & FalseClass
            source_fields_mapping[tf_hash['name']] = tf_hash['name']
            source_fields_mapping.merge!(tf_hash['nested_fields'].map { |nf| [nf['name'], nf['name']] }.to_h) if tf_hash['field_type'].to_s == NESTED_FIELD
          end
        end
        source_fields_mapping
      end

      def fetch_source_fields_mapping(import_type, res_body)
        case import_type.to_sym
        when :zen, :fs
          return fetch_fs_zen_source_mapping(import_type, res_body)
        when :fd
          source_fields_mapping = {}
          res_body = res_body.force_encoding('utf-8')
          reader = Nokogiri::XML::Reader(res_body)
          while reader.read
            next unless (reader.node_type == Nokogiri::XML::Reader::TYPE_ELEMENT) && (reader.name == 'helpdesk-ticket-field')

            custom_props = Import::Freshdesk::FlexiField::FieldProp.parse(reader.outer_xml)
            # next unless custom_props.name.start_with?('cf') # if not a custom field
            source_fields_mapping[custom_props.name] = custom_props.name
            source_fields_mapping.merge!(custom_props.nested_fields.map { |nf| [nf.name, nf.name] }.to_h) if custom_props.field_type.to_s == NESTED_FIELD
          end
        end
        source_fields_mapping
      end

      # Fetch shard based on domain name passed in params

      def find_domain
        params[:fs_domain]
      end

      def fetch_url(import_type, source_url)
        filename = TICKET_FIELDS_FILES[import_type]
        case import_type.to_sym
        when :zen, :fs
          api_version = "Import::Constants::#{import_type.upcase}_API_VERSION".constantize
          return "#{source_url}#{api_version}/#{filename}"
        when :fd
          url = source_url.sub(/^http:/, 'https:')
          return (url + filename)
        end
        nil
      end

      def fetch_auth(import_type, args)
        case import_type.to_sym
        when :zen
          return ["#{args[:username]}/token", args[:api_key]]
        when :fd, :fs
          return [args[:api_key], '']
        end
        []
      end

      def fetch_url_with_auth(import_type, args = {})
        return fetch_url(import_type, args[:source_url]), fetch_auth(import_type, args)
      end
    end
  end
end
