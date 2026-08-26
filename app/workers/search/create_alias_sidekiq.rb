module Search

  class CreateAliasSidekiq < BaseWorker
    
    sidekiq_options queue: :es_alias_queue

    def perform(args)
      args.symbolize_keys!
      account = Account.current
      SearchService::Client.new(account.id, args[:is_sandbox]).tenant_bootstrap
      account.departments.find_in_batches(batch_size: 300) do |items|
        items.map(&:send_to_esv2)
      end
      Sharding.run_on_replica do
        if args[:sign_up]
          ["tickets","problems", "itil_changes", "releases"]. each do |model_assoc|
              account.send(model_assoc).visible.find_in_batches(:batch_size => 300) do |items|
                #forcing true in update es index to update count cluster as well
                items.each { |item| item.update_es_index(true) }
              end
          end


          account.itil_tasks.find_in_batches(:batch_size => 300) do |items|
            items.each { |item| item.update_es_index(true) }
          end

          %w(solution_articles itil_notes catalog_items). each do |model_assoc|
              account.send(model_assoc).visible.find_in_batches(:batch_size => 300) do |items|
                items.each { |item| item.update_es_index }
              end
          end

          account.users.visible.find_in_batches(batch_size: 300) do |users|
            users.each { |user| user.send_to_esv2_and_central }
          end

          %w(config_items cmdb_contracts scn_automations canned_responses itil_products itil_vendors). each do |model_assoc|
              account.send(model_assoc).find_in_batches(:batch_size => 300) do |items|
                items.each { |item| item.update_es_index }
              end
          end

          account.notes.visible.exclude_source('meta').find_in_batches(:batch_size => 300) do |notes|
            notes.each { |note| note.update_es_index }
          end

          #Uncomment when fixtures are added for workflow
          ActsAsTenant.with_tenant account do
            account.all_workflows.includes(:main_event).each do |workflow|
              workflow.main_event.update_es_index
            end
          end
        end
      end
    end

  end

end