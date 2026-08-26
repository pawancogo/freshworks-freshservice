# frozen_string_literal: true

module InstanceManagement
  module Modules
    class AccountAdditionalConfiguration < InstanceManagement::Core::Configuration
      include Itil::RedisKeys

      attr_reader :exported_flags
      FLAG_DEPENDENCIES = YAML.load_file(Rails.root.join('config/temp_features.yml'))['required_flags']

      def scoper
        AccountAdditionalSettings.where(account_id: Account.current.id)
      end

      def export(model)
        AccountAdditionalConfigsBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(record, api_name, model_hash, import_options = {})
        @exported_flags = model_hash[:flags]
        exported_flags.each { |flag_config| create_flag(flag_config) }
        model_hash[:features].each do |f_n|
          create_feature(f_n)
        end

        # When sandbox account created without this PO & contracts features fails because of missing service forms,
        # This has to be fixed properly.
        # Added PO & contracts features temporarily for creating sandbox account.
        if Account.current.itam_powered_from_device42?
          [:purchase_order, :contract].each do |f_n|
            create_feature(f_n)
          end
        end

        create_addon_mapping(model_hash[:addons])
        Account.current.subscription.safe_send(:import_agent_limit, nil, nil, {'agent_limit' => model_hash[:agent_limit]}) if model_hash[:agent_limit].present?

        create_configs(model_hash[:configs]) if model_hash[:configs].present?

        set_redis_keys(model_hash[:redis_keys]) if model_hash[:redis_keys].present?

        Account.current.features.sandbox_display.destroy unless Account.current.features_included?(:sandbox)
        import_result(:completed, Account.current)
      end

      private

      def create_feature(f_n)
        begin
          Account.current.features.public_send(f_n).create if feature_present?(f_n)
        rescue Features::RequirementsError
          create_dependent_features(f_n)
        rescue => ex
          Rails.logger.info("Error while creating feature in account additional import - #{ex.inspect}")
          self.import_status = :partially_completed
        end
      end

      def create_flag(flag)
        if Account.current.flag_dependency_met?(flag)
          Account.current.safe_send("enable_#{flag}!") if flag_present?(flag)
          sync_flag_to_approval_service if flag.to_s.eql?('parallel_approvals')
        else
          required_flags = FLAG_DEPENDENCIES[flag.to_s]['required_flags']
          required_flags.each { |req_flag| create_flag(req_flag) if exported_flags.include?(req_flag) }
          Account.current.safe_send("enable_#{flag}!") if flag_present?(flag)
          sync_flag_to_approval_service if flag.to_s.eql?('parallel_approvals')
        end
      end

      def create_dependent_features(f_n)
        feature_class = Features::Feature.sym_to_class(f_n)
        feature_class.required_features.each { |req_f| create_feature(Features::Feature.class_to_sym(req_f)) }
      end

      def flag_present?(flag)
        Account.current.respond_to?("enable_#{flag}!") && !Account.current.safe_send("#{flag}?")
      end

      def feature_present?(f_n)
        Account.current.features.respond_to?(f_n) && !Account.current.features.safe_send("#{f_n}?")
      end

      def create_addon_mapping(addon_hash)
        return if addon_hash.blank?
        quantity_hash = {}
        addon_hash.each do |a_h|
          quantity_hash[a_h[:subscription_addon_id].to_s] = a_h[:quantity]
        end
        Subscription::AddonMapping.where(account_id: Account.current.id).new.im_reverse_sync(:save, quantity_hash.keys, { 'quantity_hash' => quantity_hash, 'bulk_operation' => true })
      end

      def create_configs(configs)
        configs.each do |config|
          config_rule = Account.current.configs.find_or_initialize_by(config_type: config[:config_type])
          config_rule.assign_attributes(config)
          config_rule.save!
        end
      end

      def set_redis_keys(redis_key_values)
        redis_key_values.each do |key, value|
          next if value.blank?
          BaseRedis.set_key(Itil::RedisKeys.const_get(key) % {account_id: Account.current.id}, value)
        end
      end

      def sync_flag_to_approval_service
        SidekiqWorker.enqueue(ApprovalsService::ApprovalFlagSyncWorker, {})
      end
    end
  end
end
