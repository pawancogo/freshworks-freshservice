class MigrationTemplates::TenantsByPlan < MigrationTemplates::Template
    
    CUSTOM_LEVELS = [
        :trial_accounts,
        :free_accounts,
        :paid_accounts,
        :suspended_accounts
    ]
    private_constant :CUSTOM_LEVELS
    
    def self.execute!(args, &block)
        additional_scope = fetch_level(args[:level])
        MigrationTemplates::Tenant.all_shards_iterator(scope: additional_scope) do |tenant|
            args[:params] = tenant
            super(args)
        end
        enqueue_next_level(args)
    end
end