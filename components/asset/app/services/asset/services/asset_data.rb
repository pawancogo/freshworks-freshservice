# frozen_string_literal: true
module Asset
  module Services
    class AssetData < ApplicationService
      include DateTimeFormatter

      def initialize(args = {})
        @asset = args[:asset] # expect Cmdb::ConfigItem instance
        @fields = args[:fields]
        @source = args[:source]
        @is_translate = args[:is_translate]
        @date_only_format = args[:date_only_format]
        @date_format = args[:date_format]
        @association = args[:association] # boolean value is set when the response is expected in hash format {id: id, name: name} for associations
      end

      def call
        return if @asset.nil?
        # As of now it responds with only common fields data
        fields_filtered_response
      end

      private

      # def response
      #   # Generic response - change when needed
      #   Asset::ConfigItemBlueprint.render_as_hash(@asset, { view: :private_api_show })
      # end

      def fields_filtered_response
        response = {}
        @fields.each do |field_hash|
          data = format_asset_field_value(field_hash)
          data = data.nil? ? '--' : data if @source == 'data_table'
          response[field_name(field_hash)] = data
        end
        response
      end

      def field_name(field_hash)
        if @association and field_hash.dig('field_options', 'association').present?
          ( field_hash.dig('field_name') == 'ci_type_id' ) ? 'asset_type' : field_hash.dig('field_options', 'association')
        elsif @source == 'api' and field_hash.dig('field_options', 'api_key_name').present?
          field_hash.dig('field_options', 'api_key_name').presence
        elsif @source == 'data_table'
          field_hash[:name]
        else
          field_hash['field_name']
        end
      end

      def format_asset_field_value(field_hash)
        if @association
          field_method = field_hash.dig('field_options', 'api_method_name').presence || (field_hash.dig('field_options', 'association').present? ? "#{field_hash.dig('field_options', 'association')}_hash" : field_hash['field_name'])
        elsif @source.eql?('api')
          field_method = field_hash.dig('field_options', 'api_method_name').presence || field_hash['field_name']
        else
          field_method = field_hash.dig('field_options', "#{@source}_method_name").presence || field_hash.dig('field_options', 'method_name').presence || field_hash['field_name']
        end
        field_value = respond_to?(field_method, true) ? safe_send(field_method) : @asset.safe_send(field_method)
        case field_hash['col_type']
        when 'date_only'
          ( @date_only_format.present? && field_value.present? ) ? formated_date(field_value, @date_only_format) : field_value
        when 'date'
          ( @date_format.present? && field_value.present? ) ? formated_date(field_value, @date_format) : field_value
        when 'boolean'
          return field_value if @source == 'api'
          is_enforce_english = @is_translate ? {} : { locale: :en }
          field_value ? I18n.t('js_translations.text_yes', **is_enforce_english) : I18n.t('js_translations.text_no', **is_enforce_english)
        when 'paragraph'
          @source.eql?('api') ? field_value : RailsFullSanitizer.sanitize(field_value)
        else
          field_value
        end
      end
    end
  end
end
