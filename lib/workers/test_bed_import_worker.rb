# frozen_string_literal: true

module Workers
  class TestBedImportWorker < BaseWorker
    sidekiq_options queue: :im_data_importer, retry: 3
    def perform(args)
      uniq_job_id = args[:uniq_job_id]
      Rails.logger.tagged("[TestBedImport] [#{uniq_job_id}]") do
        test_bed_export_info = args[:test_bed_export_info].deep_symbolize_keys

        target_domain = Faker::Internet.domain_word
        im = InstanceManagement::ClonedInstance.new(
            name: target_domain,
            description: "Custom clone for #{test_bed_export_info[:account_name]}",
            clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
            status: InstanceManagement::ClonedInstance.statuses[:in_progress],
            source_account_id: test_bed_export_info[:config_set_info][:source_account_id],
            parent_account_id: test_bed_export_info[:config_set_info][:source_account_id],
        )
        im.save(validate: false)

        import_manager = MigrationService::TestBed::ImportManager.new(test_bed_export_info, target_domain, im)
        destination_account = import_manager.create_clone_account

        test_bed_export_info[:target_account_id] = destination_account.id
        MigrationService::TestBed::Transfer.new(test_bed_export_info).transfer!

        Sharding.select_shard_of(destination_account.id) do
          begin
            Account.fetch_by_id(destination_account.id).make_current
            ActsAsTenant.current_tenant = Account.current
            InstanceManagement::ClonedInstance.create_default_instance

            import_manager.update_export_info({target_account_id: destination_account.id})
            import_manager.import

            co_api_names = Account.current.business_objects.collect(&:api_name)
            InstanceManagement::Modules::Utils::CoRecordImporter.new({
              source_account_id: test_bed_export_info[:source_account_id],
              target_account_id: test_bed_export_info[:target_account_id],
              api_name_lego_entiy_hsh: {}
            }).execute(co_api_names)

            BaseRedis.add_to_hash("import_#{uniq_job_id}", test_bed_export_info[:source_account_id], destination_account.id)
          rescue => ex
            MigrationService::AccountService.log("ex.message: #{ex.message}")
            MigrationService::AccountService.log("ex.backtrace: #{ex.backtrace}")
          ensure
            Account.reset_current
            ActsAsTenant.current_tenant = nil
          end
        end
      end
    end
  end
end
