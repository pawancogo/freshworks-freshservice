# frozen_string_literal: true

require 'net/http'
require 'uri'

module Integration
  module Entity
    module EntityApiHelpers
      ENTITIES_BASE_PATH = '/api/_/entities'

      # Ensures Account#entity_form_from_cache succeeds for entity-fields API examples.
      #
      # Integration tests route Formserv HTTP to FakeFormserv (see spec/support/webmock_helper.rb). FakeFormserv
      # persists each form document at spec/fixtures/files/temp_formserv<TEST_ENV_NUMBER>_<docId>.json. If that file
      # is missing, GET /api/v1/forms/:id returns 404, include_fields fails, and entity_form_from_cache
      # returns nil — then Entity::EntityFieldsController hits nil.fields.
      #
      # This re-seeds the DB row via Seeds::FixtureHandler and, when the cache still cannot load fields,
      # PUTs the default entity field payload to FakeFormserv so subsequent GET succeeds.
      def prepare_entity_fields_integration_account!
        @account.make_current
        Seeds::FixtureHandler.seed(:account, ['entity_form'])
        @account.reload
        @account.clear_entity_form_from_cache

        return if @account.entity_form_from_cache.present?

        entity_form = @account.entity_form
        raise 'integration setup: expected entity_form for account' unless entity_form

        # Formserv doc id lives on the service_forms row (see acts_as_form / ServiceForm), not #entity_form_id.
        doc_id = entity_form.service_form_id
        raise 'integration setup: expected service_form_id (formserv doc id) on entity_form' if doc_id.blank?

        put_default_entity_form_to_fake_formserv!(doc_id)
        @account.clear_entity_form_from_cache

        return if @account.entity_form_from_cache.present?

        raise 'integration setup: entity_form_from_cache still nil after reseeding and FakeFormserv PUT'
      end

      # Private /api/_/ requests resolve the user via session (set_user_from_session) before Basic runs on
      # that path; include Authlogic cookie so integration specs do not depend on order/cookie pollution.
      def entity_headers(user)
        headers.merge(
          'Authorization' => generate_authorization_header(user),
          'HTTP_COOKIE' => generate_cookie(user)
        )
      end

      def get_entities(params: {}, user:)
        get ENTITIES_BASE_PATH, params: params, headers: entity_headers(user)
      end

      def get_entity(display_id, user:)
        get "#{ENTITIES_BASE_PATH}/#{display_id}", headers: entity_headers(user)
      end

      def post_entity(attrs, user:)
        post ENTITIES_BASE_PATH, params: { entity: attrs }, headers: entity_headers(user), as: :json
      end

      def patch_entity(display_id, attrs, user:)
        patch "#{ENTITIES_BASE_PATH}/#{display_id}", params: { entity: attrs }, headers: entity_headers(user), as: :json
      end

      def delete_entity(display_id, user:)
        delete "#{ENTITIES_BASE_PATH}/#{display_id}", headers: entity_headers(user)
      end

      private

      def put_default_entity_form_to_fake_formserv!(doc_id)
        base_url = FORMSERV_CONFIG.fetch('formserv_url')
        uri = URI.parse("#{base_url}/#{doc_id}")
        req = Net::HTTP::Put.new(uri.request_uri)
        req['Content-Type'] = 'application/json'
        req.body = default_entity_form_formserv_json(doc_id)

        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https') do |http|
          res = http.request(req)
          raise "FakeFormserv PUT failed: #{res.code} #{res.body}" unless res.is_a?(Net::HTTPSuccess)
        end
      end

      def default_entity_form_formserv_json(doc_id)
        fields = FormService::EntityFields.get_default_fields.map do |field|
          entity_form_field_hash_for_fake_formserv(field)
        end

        now = Time.now.utc.strftime('%Y-%m-%d %H:%M:%S')
        {
          'docId' => doc_id,
          'version' => 0,
          'fields' => fields,
          'bundle_id' => [],
          'avatars' => {},
          'created_at' => now,
          'updated_at' => now
        }.to_json
      end

      def entity_form_field_hash_for_fake_formserv(field)
        {
          'label' => I18n.t(field[:label]),
          'name' => field[:name].to_s,
          'column_name' => field[:column_name].to_s,
          'placeholder' => field[:placeholder].present? ? I18n.t(field[:placeholder]) : '',
          'type' => field[:type],
          'default' => field[:default],
          'required' => field[:required],
          'custom' => field[:custom],
          'editable' => field[:editable],
          'position' => field[:position],
          'deleted' => false,
          'visible' => field[:visible],
          'choices' => (field[:choices] || []).map(&:stringify_keys),
          'field_options' => (field[:field_options] || {}).deep_stringify_keys,
          'fields' => []
        }
      end
    end
  end
end
