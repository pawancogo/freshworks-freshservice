# frozen_string_literal: true
require 'spec_helper'
require 'rubocop'
require 'rubocop/rspec/support'
require_relative '../../runway/fs_cops/memoization_enforcer'

RSpec.describe RuboCop::Cop::MemoizationEnforcer do
  include RuboCop::RSpec::ExpectOffense

  subject(:cop) { described_class.new }

  it 'does not register an offense for memoized cache fetch inside begin block with a method call' do
    expect_no_offenses(<<~RUBY)
      def onhold_and_closed_statuses_from_cache
        @onhold_and_closed_statuses_from_cache ||= begin
          key = MemcacheKeys.key(:temp, id)
          MemcacheKeys.fetch(key) { some_expression }
        end
      end
    RUBY
  end

  it 'does not register an offense for memoized cache with an instance variable' do
    expect_no_offenses(<<~RUBY)
      def some_method
         @cache ||= MemcacheKeys.fetch(MemcacheKeys.key(:ticket_onhold_closed_statuses, self.id)) { Helpdesk::TicketStatus.onhold_and_closed_statuses(self) }
      end
    RUBY
  end

  it 'does not register an offense for memoized cache with an instance variable with id as a parameter' do
    expect_no_offenses(<<~RUBY)
      def some_method
         @cache[id] ||= MemcacheKeys.fetch(MemcacheKeys.key(:ticket_onhold_closed_statuses, id)) { Helpdesk::TicketStatus.onhold_and_closed_statuses(self) }
      end
    RUBY
  end

  it 'does not register an offense when memoize_results is used' do
    expect_no_offenses(<<~RUBY)
      def custom_translations_from_cache
        memoize_results(:"@custom_translations") do
          key = MemcacheKeys.multi_key(:custom_translations, 1, 1)
          MemcacheKeys.fetch(key) { CustomTranslate.cache_hash(1) }
        end
      end
    RUBY
  end

  it 'does not register an offense when instance_variable_defined? method is used' do
    expect_no_offenses(<<~RUBY)
      ::Archival::ArchivalConstants::ARCHIVED_ENTITIES.each do |entity_name|
        define_method("test_archival_lego_entityid_from_cache") do
          return if !Account.current.safe_send("test_archival?")
          return instance_variable_get("@account_test_archival_entity_id") if instance_variable_defined?("@account_test_archival_entity_id")
          key = MemcacheKeys.key("account_test_archival_entity_id".to_sym, id)
          formid_val = MemcacheKeys.fetch(key) { Account.current.service_forms.find_by(module_id: FormService::Constants::FORM_MODULES["test_archival".to_sym])&.service_form_id }
          instance_variable_set("@account_test_archival_entity_id", formid_val) if formid_val.present?
        end
      end
    RUBY
  end

  it 'does not register an offense when instance_variable_defined? is used' do
    expect_no_offenses(<<~RUBY)
      def workspace_logo_url_from_cache
        return @workspace_logo_url_from_cache if instance_variable_defined?("@workspace_logo_url_from_cache")
        workspace_logo_url = begin
          key = MemcacheKeys.multi_key(:workspace_logo, display_id, account_id)
          MemcacheKeys.fetch(key, Workspace::WORKSPACE_LOGO_EXPIRY) do
            if workspace_logo.blank?
              { ws_logo_meta: { logo_icon: logo_icon, logo_id: logo_id } }
            else
              { ws_logo_meta: { content_path: workspace_logo.content.path(:original), bucket_name: workspace_logo.content.bucket_name, logo_icon: logo_icon, logo_id: logo_id  } }
            end
          end
        end
        @workspace_logo_url_from_cache = workspace_logo_url.present? ? CloudAdapter::Storage.url_for(workspace_logo_url.dig(:ws_logo_meta, :content_path), workspace_logo_url.dig(:ws_logo_meta, :bucket_name), expires_in: Workspace::WORKSPACE_LOGO_EXPIRY, secure: true) : nil
        return @workspace_logo_url_from_cache
      end
    RUBY
  end

  it 'does not register an offense when memoized with RequestStore with begin block' do
    expect_no_offenses(<<~RUBY)
        def custom_translations_from_cache_temp_request_store(lang)
          RequestStore.store[:custom_translations] ||= begin
            key = MemcacheKeys.multi_key(:custom_translations, self.id, lang)
            MemcacheKeys.fetch(key) { CustomTranslate.cache_hash(lang) }
          end
        end
    RUBY
  end

  it 'does not register an offense when memoized with RequestStore.store' do
    expect_no_offenses(<<~RUBY)
        def custom_translations_from_cache_temp_request_store(lang)
          RequestStore.store[:custom_translations] ||=
            MemcacheKeys.fetch(MemcacheKeys.multi_key(:custom_translations, self.id, lang)) { CustomTranslate.cache_hash(lang) }
        end
    RUBY
  end

  it 'does not register an offense when memoized with RequestStore.write' do
    expect_no_offenses(<<~RUBY)
        def custom_translations_from_cache_temp_request_store(lang)
          RequestStore.write(:custom_translations, MemcacheKeys.fetch(MemcacheKeys.multi_key(:custom_translations, self.id, lang)) { CustomTranslate.cache_hash(lang) })
        end
    RUBY
  end

  it 'registers an offense for non-memoized cache fetch' do
    expect_offense(<<~RUBY)
      def some_method
        MemcacheKeys.fetch("key") { some_expression }
        ^^^^^^^^^^^^^^^^^^^^^^^^^ Cop/MemoizationEnforcer: Memoize the result of MemcacheKeys.fetch using instance variables to avoid repeated computation and IO calls.
      end
    RUBY
  end

  it 'registers an offense for non-memoized cache fetch with a method call' do
    expect_offense(<<~RUBY)
      def some_method
        MemcacheKeys.fetch(MemcacheKeys.key(:key, id)) { some_expression }
        ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ Cop/MemoizationEnforcer: Memoize the result of MemcacheKeys.fetch using instance variables to avoid repeated computation and IO calls.
      end
    RUBY
  end

  it 'registers an offense for non-memoized cache fetch' do
    expect_offense(<<~RUBY)
      def fetch_by_organisation_id(organisation_id)
        return if organisation_id.blank?
        key = MemcacheKeys.key(:organisation_by_organisation_id, organisation_id)
        MemcacheKeys.fetch(key) { Organisation.find_by(org_uid: organisation_id) }
        ^^^^^^^^^^^^^^^^^^^^^^^ Cop/MemoizationEnforcer: Memoize the result of MemcacheKeys.fetch using instance variables to avoid repeated computation and IO calls.
      end
    RUBY
  end
end
