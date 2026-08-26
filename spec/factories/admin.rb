# frozen_string_literal: true
FactoryBot.define do
  # WorkspaceHelper default display_id; starts above :workspace factory sequence (1_000_000_000) to avoid collisions.
  sequence(:workspace_helper_display_id, 2_000_000_000)

  factory :approval_module_mapping do
  end

  factory :portal, class: Portal do
    sequence(:name) { |n| "Test Portal #{n}" }
    sequence(:portal_url) { |n| "test#{n}.freshservice.com" }
    preferences { {} }
    main_portal { false }

    trait :main_portal do
      main_portal { true }
      name { 'Main Portal' }
      portal_url { 'main.freshservice.com' }
    end
  end

  #    factory :portal_template, :class => Portal::Template do
  #      preferences "something"
  #    end
  factory :admin_user do
    role { 9 }
  end

  factory :account do
    #      create_subscriptions
    sequence(:name) { |n| "foo#{n}" }
    sequence(:full_domain) { |n| "foo#{n}.freshdesk.com" }
    time_zone { "Chennai" }
    sequence(:shared_secret) { |n| "f8c5eb47e87#{n}5f4ffcc19561503fa8d2" }
    sequence(:domain) { |n| "foo#{n}" }
    plan { 4 } # SubscriptionPlan.find_by_name("Estate")
  end

  factory :dynamic_notification_templates, class: DynamicNotificationTemplate do
    email_notification_id { "3" }
    category { "2" }
    language { "7" }
    description { "French new ticket" }
    subject { "French new ticket" }
    outdated { false }
    active { true }
  end

  factory :workspace, class: Workspace do
    sequence(:display_id, 1_000_000_000) # Unique per workspace; fits 4-byte integer (max 2_147_483_647)
    name { "Testing Workspace" }
    primary { false }
    restricted { false }
    template_type { 1 }
    state { Workspace::WORKSPACE_STATE[:active] }
  end

  factory :workspace_privilege, class: WorkspacePrivilege do
    workspace
    user
  end

  # factory :main_portal, :class => Portal do
  #   default_preferences =  HashWithIndifferentAccess.new({:bg_color => "#efefef",:header_color => "#252525", :tab_color => "#006063"})
  #   locale =  I18n.default_locale
  #   sequence(:name) { |n| "foo#{n}" }
  #   language locale.to_s
  #   preferences default_preferences
  #   main_portal true
  # end

  # factory :subscription do
  #   amount 49.00
  # end

  factory :admin_canned_responses, class: Admin::CannedResponses::Response do
    title { "TestingCannedResponse" }
    content_html { "Test Response content" }
    folder_id { 1 }
  end

  factory :ca_folders, class: Admin::CannedResponses::Folder do
    name { "TestingCannedResponseFolder" }
  end

  factory :roles, class: Role do
    name { "TestingRoles" }
  end

  factory :quest, class: Quest do
    name { "TestingQuest" }
  end

  factory :subscription_announcement, class: SubscriptionAnnouncement do
    title { Faker::Lorem.sentence(word_count: 10) }
    message { { en: Faker::Lorem.sentence(word_count: 10) } }
    starts_at { Time.zone.now - 2.days }
    ends_at { 2.days.from_now }
    notification_type { 2 }
    criteria { { type: "Error", close: true, current_plan: "manage_tickets", plans: ["forest"], permissions: ["manage_tickets"] } }
  end

  factory :employee_onboarding_templates, class: EmployeeOnboardingTemplate do |_t|
    sequence(:name) { |n| "Testing Onboarding Template#{n}" }
    description { Faker::Lorem.sentence(word_count: 10) }
    template_type { 3 }
  end

  factory :servicebot_mappings, class: ServicebotMappings do
  end

  factory :employee_offboarding_templates, class: Offboarding::Template do |_t|
    sequence(:name) { |n| "Testing Onboarding Template#{n}" }
    description { Faker::Lorem.sentence(word_count: 10) }
    template_type { 4 }
  end
end
