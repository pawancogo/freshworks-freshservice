class MultiAccountMspDigest < BaseWorker
    
  sidekiq_options queue: :scripts

  POD_REGION_MAPPINGS = { "us-east-1" => "us", "eu-central-1" => "eu", "eu-west-1" => "eu", "ap-southeast-2" => "au", "ap-south-1" => "ind", "me-central-1" => "mec", "eu-north-1" => "eun" }.freeze

  def perform(args)
    peer_accounts_data = []
    peer_accounts_data << ['Organization Id', 'Organization Name', 'Account Id', 'Account Name',
                           'Account URL', 'Account State', 'Account Plan', 'No Of full time Agents',
                           'No of Assets', 'Account Next Renewal', 'Account Billing cycle'].freeze
    org_logs = CSV.generate do |org_csv|
      org_csv << ['Organization Id', 'Organization Name', 'Peer Accounts count',
                  'Organization State', 'Organization Plan',
                  'Organization Next Renewal', 'Organization Billing cycle',
                  'Organization Agent limit', 'Organization unique agents count',
                  'Organization Assets limit', 'Organization actual assets count', 'Organisation Version', 'Organisation URL'].freeze
      Organisation.where(msp_org: true).find_each do |orgn_rec|
        org_data = { orgn_id: orgn_rec.id, orgn_name: orgn_rec.name }
        org_accs_cnt, org_agent_limit, org_asset_limit, org_actual_assets_cnt = 0,0,0,0
        org_version = 'V1'
        uniq_emails, org_state, org_plan, org_next_renewal, org_billing_cycle = [], [], [], [], []
        orgn_rec.org_accounts.find_each do |orgn_acc_rec|
          begin
            Sharding.admin_select_shard_of(orgn_acc_rec.account_id) do
              Sharding.run_on_replica do
                acc = Account.fetch_by_id(orgn_acc_rec.account_id).make_current
                # Clean this place once all accounts are moved to V2
                next if acc.freshid_org_v2_enabled? && !acc.features_included?(:multi_account_msp)
                acc_sub = acc.subscription_from_cache
                acc_agents = acc.full_time_agents.preload(:user)
                acc_agent_emails = acc_agents.map(&:email)
                # The order of values is important as we are matching headers with values here
                peer_acc_data = { orgn_id: org_data[:orgn_id], orgn_name: org_data[:orgn_name], acc_id: acc.id, acc_name: acc.name,
                                  acc_full_domain: acc.full_domain, acc_state: acc_sub.state, acc_plan: acc_sub.subscription_plan.name,
                                  acc_agents_count: acc_agent_emails.size, acc_assets_count: acc_sub.total_assets,
                                  acc_next_renewal: acc_sub.next_renewal_at.to_fs(:short_day).strip, acc_billing_cycle: acc_sub.renewal_period }
                peer_accounts_data << peer_acc_data.values
                org_accs_cnt += 1
                org_state |= [acc_sub.state]
                org_plan |= [acc_sub.subscription_plan.name]
                org_next_renewal |= [acc_sub.next_renewal_at.to_fs(:short_day).strip]
                org_billing_cycle |= [acc_sub.renewal_period]
                acc_agent_limit = acc_sub.agent_limit.presence || 0
                org_agent_limit = (org_agent_limit > acc_agent_limit ) ? org_agent_limit : acc_agent_limit
                uniq_emails |= acc_agent_emails
                acc_asset_limit = acc_sub.asset_limit.presence || 0
                org_asset_limit = (org_asset_limit > acc_asset_limit ) ? org_asset_limit : acc_asset_limit
                org_actual_assets_cnt += acc_sub.total_assets
                org_version = 'V2' if acc.freshid_org_v2_enabled?
              end
            end
          rescue
            next
          end
        end
        org_state = (org_state.length == 1) ? org_state.first : nil
        org_plan = (org_plan.length == 1) ? org_plan.first : nil
        org_next_renewal = (org_next_renewal.length == 1) ? org_next_renewal.first : nil
        org_billing_cycle = (org_billing_cycle.length == 1) ? org_billing_cycle.first : nil
        org_domain = orgn_rec.domain
        # The order of values is important as we are matching headers with values here
        # orgn_id and orgn_name are added at first
        org_data.update({ peer_accs_cnt: org_accs_cnt, org_state: org_state, org_plan: org_plan,
                          org_next_renewal: org_next_renewal, org_billing_cycle: org_billing_cycle,
                          org_agent_limit: org_agent_limit, org_uniq_agents_cnt: uniq_emails.length,
                          org_asset_limit: org_asset_limit, org_actual_assets_cnt: org_actual_assets_cnt,
                          org_version: org_version, org_domain: org_domain})
        org_csv << org_data.values
      end
    end
    if peer_accounts_data.length > 1
      peer_accs_logs = peer_accounts_data.map(&:to_csv).join
      send_digest_mail(peer_accs_logs, org_logs)
    end
  end

  private

  def send_digest_mail(peer_accs_logs, org_logs)
    gen_date_str = Time.now.to_fs(:short_day).strip.tr(' ', '_')
    pod_reg = CommonConstants::POD_REGION_MAPPINGS[PodConfig['CURRENT_REGION']]
    mail_args = { content: "<p>Please find the Daily digest details attached</p>", to: CustomMailer::DEVOPS_RECIPIENTS[:cc],
                  from: Freshservice::Support.email, subject: "[Freshservice-#{pod_reg}]: Multi Account MSP Daily Digest - #{gen_date_str}" }
    mail_args[:cc] = ['deepika.selvaraj@freshworks.com', 'lakshmy.govind@freshworks.com'] if Rails.env.production?
    mail_args[:csvs] = { "all_peer_acc_details_#{pod_reg}_#{gen_date_str}.csv" => peer_accs_logs,
                         "all_org_details_#{pod_reg}_#{gen_date_str}.csv" => org_logs }
    CustomMailer.post(mail_args).deliver_custom
  end
end
