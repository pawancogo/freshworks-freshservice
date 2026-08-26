namespace :marketplace_sync do

  ##### USAGE:
  ##### rake marketplace_sync:ni ACCOUNT_ID=1
  desc "Sync Marketplace installed native integrations with helpkit data"
  task :ni => :environment do
    include Marketplace::ApiMethods
    include Integrations::Constants

    if ENV['ACCOUNT_ID'].blank?
      puts "Rake expects ACCOUNT_ID !!"
      exit(1)
    end

    Sharding.select_shard_of(ENV['ACCOUNT_ID']) do
      Sharding.run_on_replica do
        account = Account.fetch_by_id(ENV['ACCOUNT_ID'])
        account.make_current

        # Get all installed native integrations from marketplace
        installed_ni_payload = account_payload(Marketplace::ApiEndpoint::ENDPOINT_URL[:installed_extensions] % 
                  { :product_id => PRODUCT_ID, :account_id => Account.current.id},
                  {}, {:type => Marketplace::Constants::EXTENSION_TYPE[:ni]})
        installed_ni_response = get_api(installed_ni_payload, MarketplaceConfig::ACC_API_TIMEOUT)
        if error_status?(installed_ni_response)
          puts "Error in fetching installed native integrations"
          return
        else
          puts "Fetched installed native integrations"
        end

        # Delete all installed native integrations in marketplace
        installed_ni_response.body.each do |installed_ni|
          delete_params = { :extension_id => installed_ni['extension_id']
                          }
          delete_response = uninstall_extension(delete_params)
          if error_status?(delete_response)
            puts "Error in Deleting Native Integrations"
            return
          else
            puts "Deleted"
          end
        end

        Integrations::Application.where("account_id = ? and application_type != ?",0,"freshplug" ).each do |application|
          installed_app = application.installed_applications[0]
          application_name = CLONED_APP_LIST.include?(application.name) ? "#{application.name}-freshservice" : application.name
          unless installed_app.blank?
            # Fetch latest detail of installed native integrations
            latest_details_response = ni_latest_details(application_name)
            if error_status?(latest_details_response)
              puts "Error in fetching ni details of #{application_name}"
              return
            else
              puts "Fetched details for #{application_name}"
            end
            
            # Install ni in marketplace
            extension_details = latest_details_response.body
            install_params = {
                    extension_id: extension_details['extension_id'],
                    configs: installed_app.configs,
                    enabled: Marketplace::Constants::EXTENSION_STATUS[:enabled],
                    type: Marketplace::Constants::EXTENSION_TYPE[:ni],
                    organisation_id: account.organisation.org_uid,
                    freshid_account_id: account.freshid_account_id
                  }
            install_extension_response = install_extension(install_params)
            if error_status?(install_extension_response)
              puts "Error in installing ni : #{application_name}"
              return
            else
              account.features.fa_developer.create if (!account.features_included?(:fa_developer) && !account.plan_name.eql?(:sprout))
              puts "Installed : #{application_name}"
            end
          end
        end

        Account.reset_current_account
      end
    end
  end
end
